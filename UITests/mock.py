"""Stands in for Gemini while the keyboard is tested in the simulator.

It answers the questions the keyboard asks with fixed text, so what is tested is the keyboard:
that it asks, reads the answer and writes it in the right place. It says nothing about language quality.
"""
import base64
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG = "/tmp/kb-mock.txt"
SEA = {"German": "Ich gehe morgen ans Meer", "Italian": "Domani vado al mare", "English": "I'm going to the beach tomorrow"}


def answer(system: str, parts: list) -> str:
    text = next((p["text"] for p in parts if "text" in p), "")
    if "Write down exactly" in system:
        with open("/tmp/kb-heard.wav", "wb") as f:
            f.write(base64.b64decode(parts[-1]["inlineData"]["data"]))
        return "ابعثلي voice note توا"
    if "Listen to the recording" in system:
        return json.dumps({"said": "نجي بعد ساعة", "out": "Ich komme in einer Stunde"}, ensure_ascii=False)
    if "They copied a message" in system:
        return json.dumps({"meaning": "يسألك إن كنت تستطيع العمل غدًا من السادسة صباحًا بدل زميلك المريض.", "replies": [
            {"text": "Ja, das geht. Bis morgen!", "arabic": "نعم، أستطيع. إلى الغد!"},
            {"text": "Leider kann ich morgen nicht.", "arabic": "للأسف لا أستطيع غدًا."},
            {"text": "Ab sieben Uhr würde es gehen.", "arabic": "أستطيع من السابعة."}]}, ensure_ascii=False)
    if "Rewrite the message" in system:
        return "تحية طيبة وبعد"
    into = next((n for n in SEA if f"into {n}" in system), None)
    if "Translate the message." in system:
        return SEA.get(into, "…")
    out = {"fixes": [{"wrong": "للبحرر", "right": "للبحر"}] if "للبحرر" in text else []}
    if '"translation"' in system:
        out["translation"] = SEA.get(into, "…")
    return json.dumps(out, ensure_ascii=False)


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        system = body["systemInstruction"]["parts"][0]["text"]
        parts = body["contents"][0]["parts"]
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
