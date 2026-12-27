"""Stands in for Gemini while the keyboard is tested in the simulator.

It answers the questions the keyboard asks with fixed text, so what is tested is the keyboard:
that it asks, reads the answer and writes it in the right place. It says nothing about language quality.
"""
import base64
import json
import subprocess
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG = "/tmp/kb-mock.txt"
#: A text with this word fails until it has been asked about this many times; each question tries two models.
BROKEN, FAILS = "عطل كبير", 2
asked = refused = typed = 0
SEA = {"German": "Ich gehe morgen ans Meer", "Italian": "Domani vado al mare", "English": "I'm going to the beach tomorrow"}

#: Who is asked to speak → what was said and how he says it, with the signs that must not reach the text.
ROLES = {
    "clear pen in Modern Standard Arabic": ("نحب نحكي معاك", "أريد أن أتحدّث معك غدًا، هل تسمعني؟"),
    "a man of Quraysh": ("نحب نحكي معاك", "يا صاح! إنّ لي إليك حديثًا، فهل لك في ذلك؟"),
    "an Egyptian": ("نحب نحكي معاك", "عايز أتكلم معاك بكره!"),
    "a classical Arab poet": ("نحب نحكي معاك", "غدًا يا صديقي يطيبُ الكلامُ،\nويحلو إذا ما التقينا السلامُ."),
    "the old storyteller": ("نحب نحكي معاك", "كان يا ما كان، يا سادة يا كرام!"),
    "a great Arab orator": ("نحب نحكي معاك", "أيها الناس، غدًا نلتقي!"),
    "an Arab football commentator": ("نحب نحكي معاك.", ""),
}


def answer(system: str, parts: list) -> str:
    text = next((p["text"] for p in parts if "text" in p), "")
    if "Write down exactly" in system:
        with open("/tmp/kb-heard.wav", "wb") as f:
            f.write(base64.b64decode(parts[-1]["inlineData"]["data"]))
        # The real one forgets that it was asked for bare words, so this one always does.
        if "Latin letters by their sound" in system:
            return "N7eb na7ki m3ak 8odwa, 3andi so2al!"
        return "أبعثلي «voice note» توّا!"
    if "Listen to him, then say it your way." in text:
        said, out = next(v for k, v in ROLES.items() if k in system)
        return json.dumps({"said": said, "words": ["يا"], "out": out}, ensure_ascii=False)
    if "Listen to the recording" in system:
        return json.dumps({"said": "نجي بعد ساعة.", "out": "Ich komme in einer Stunde, okay?"}, ensure_ascii=False)
    if "Translate what they copied" in system:
        return "هل تستطيع العمل غدًا من السادسة بدل ماركو؟ هو مريض."
    if "Rewrite the message" in system:
        return "تحية طيبة وبعد"
    into = next((n for n in SEA if f"into {n}" in system), None)
    if "Translate the message." in system:
        return SEA.get(into, "…")
    out = {"fixes": [{"wrong": "الكتيبة", "right": "الكتابة"}] if "الكتيبة" in text else []}
    if '"translation"' in system:
        out["translation"] = SEA.get(into, "…")
    return json.dumps(out, ensure_ascii=False)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        """What a test cannot do from inside the simulator: look at the keyboard's process, and close it as iOS does."""
        def launch(app):
            subprocess.run(["xcrun", "simctl", "launch", "booted", app], capture_output=True)

        if self.path == "/front":
            launch("com.dh4hr1.lawha")
            said = "in front"
        elif self.path.startswith("/mode/"):
            subprocess.run(["xcrun", "simctl", "spawn", "booted", "notifyutil", "-p", "lawha.mode." + self.path[-1]], capture_output=True)
            said = "mode " + self.path[-1]
        elif self.path.startswith("/typed/"):
            said = "yes" if time.time() - typed < float(self.path.split("/")[2]) else "no"
        elif self.path.startswith("/try/"):
            subprocess.run(["xcrun", "simctl", "spawn", "booted", "notifyutil", "-p", "lawha.try." + self.path[-1]], capture_output=True)
            said = "tried"
        elif self.path.startswith("/away/"):
            how = self.path.split("/")[2:]
            if "cold" in how:
                subprocess.run(["xcrun", "simctl", "terminate", "booted", "com.dh4hr1.oldhost"], capture_output=True)
            launch("com.dh4hr1.oldhost")
            time.sleep(float(how[0]))
            if "kill" in how:
                subprocess.run(["pkill", "-9", "LawhaKeys"])
            launch("com.dh4hr1.lawha")
            said = "away and back"
        elif self.path == "/kill":
            done = subprocess.run(["pkill", "-9", "LawhaKeys"]).returncode == 0
            said = "closed" if done else "nothing to close"
        else:
            out = subprocess.run(["ps", "-axo", "pid=,rss=,comm="], capture_output=True, text=True).stdout
            said = ", ".join(f"process {l.split()[0]}, {int(l.split()[1]) // 1024} MB" for l in out.splitlines() if l.endswith("LawhaKeys")) or "no process"
        said = said.encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(said)))
        self.end_headers()
        self.wfile.write(said)

    def do_POST(self):
        raw = self.rfile.read(int(self.headers["Content-Length"]))
        if self.path == "/life":
            global typed
            if "typed".encode() in raw:
                typed = time.time()
            with open("/tmp/kb-life.txt", "ab") as f:
                f.write(raw + b"\n")
            self.send_response(204)
            self.end_headers()
            return
        body = json.loads(raw)
        system = body["systemInstruction"]["parts"][0]["text"]
        parts = body["contents"][0]["parts"]
        global asked
        if BROKEN in (parts[-1].get("text") or "") and "Listen" not in system:
            asked += 1
            if asked <= FAILS:
                self.send_response(503)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
        # A model that is overrun says nothing at all.
        if "the old storyteller" in system and "flash-lite" not in self.path:
            time.sleep(50)
        # And sometimes none of the four has a word to say.
        if "a great Arab orator" in system:
            global refused
            refused += 1
            if refused <= 4:
                self.send_response(503)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
        if '"fixes"' in system:
            time.sleep(0.9)  # as long as the real one takes, so that the waiting can be seen
        out = answer(system, parts)
        with open(LOG, "a") as f:
            f.write(f"{self.path} key={self.headers.get('x-goog-api-key')} asked={[p.get('text', 'audio') for p in parts]} answered={out}\n")
        reply = json.dumps({"candidates": [{"content": {"parts": [{"text": out}]}}]}).encode()
        try:
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(reply)))
            self.end_headers()
            self.wfile.write(reply)
        except OSError:
            pass  # nobody waited for it

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8099), Handler).serve_forever()
