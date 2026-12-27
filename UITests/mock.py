"""Stands in for Gemini while the keyboard is tested in the simulator.

It answers the questions the keyboard asks with fixed text, so what is tested is the keyboard:
that it asks, reads the answer and writes it in the right place. It says nothing about language quality.
"""
import base64
import json
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG = "/tmp/kb-mock.txt"
#: A text with this word fails until it has been asked about this many times; each question tries two models.
BROKEN, FAILS = "عطل كبير", 2
asked = 0
SEA = {"German": "Ich gehe morgen ans Meer", "Italian": "Domani vado al mare", "English": "I'm going to the beach tomorrow"}


def answer(system: str, parts: list) -> str:
    text = next((p["text"] for p in parts if "text" in p), "")
    if "Write down exactly" in system:
        with open("/tmp/kb-heard.wav", "wb") as f:
            f.write(base64.b64decode(parts[-1]["inlineData"]["data"]))
        # The real one forgets that it was asked for bare words, so this one always does.
        if "Latin letters by their sound" in system:
            return "N7eb na7ki m3ak 8odwa, 3andi so2al!"
        return "أبعثلي «voice note» توّا!"
    if "Modern Standard Arabic (الفصحى)" in system:
        return "أريد أن أتحدّث معك غدًا، هل تسمعني؟"
    if "Quraysh would have said it" in system:
        return "إنّي أُريدُ أن أُحدِّثَكَ غدًا، فهل لك في ذلك؟"
    if "Egyptian Arabic" in system:
        return "عايز أتكلم معاك بكره!"
    if "new Arabic verse" in system:
        return "غدًا ألقاكَ يا صاحِ،\nفهل تأتي مع الصبحِ؟"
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
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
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
        if '"fixes"' in system:
            time.sleep(0.9)  # as long as the real one takes, so that the waiting can be seen
        out = answer(system, parts)
        with open(LOG, "a") as f:
            f.write(f"{self.path} key={self.headers.get('x-goog-api-key')} asked={[p.get('text', 'audio') for p in parts]} answered={out}\n")
        reply = json.dumps({"candidates": [{"content": {"parts": [{"text": out}]}}]}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(reply)))
        self.end_headers()
        self.wfile.write(reply)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8099), Handler).serve_forever()
