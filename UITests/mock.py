"""Stands in for Gemini in the simulator. Its answers are fixed, so what is tested is the app: that it sends the right
thing, understands the answer and shows it. It says nothing about how well the real model understands."""
import base64, json, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

BILL = {
    "kind": "bill", "title": "فاتورة كهرباء سنوية",
    "about": "فاتورة من شركة الكهرباء Stadtwerke عن استهلاك سنة كاملة. دفعت أقساطًا أقل من استهلاكك، لذلك يطلبون الفرق.",
    "text": "السيد المحترم،\n\nاستهلكت بين 1 ديسمبر 2025 و30 نوفمبر 2026 ما مجموعه 2140 كيلوواط ساعة.\n\nبعد خصم الأقساط المدفوعة، يبقى عليك 86.40 يورو. نرجو تحويل المبلغ قبل 15 يناير 2027 مع ذكر رقم الزبون.\n\nابتداءً من فبراير يصبح القسط الشهري 62 يورو.",
    "facts": [{"label": "المبلغ", "value": "86.40 يورو"}, {"label": "آخر أجل", "value": "15 يناير 2027"}, {"label": "رقم الزبون", "value": "40718822"}, {"label": "القسط الجديد", "value": "62 يورو شهريًا"}],
    "todo": "حوّل 86.40 يورو قبل 15 يناير واكتب رقم الزبون في الحوالة.", "warning": "",
    "questions": ["لماذا ارتفع القسط؟", "هل أستطيع الدفع على أقساط؟", "ماذا لو تأخرت؟"],
    "replies": ["أريد الدفع على ثلاثة أقساط", "دفعت المبلغ اليوم", "أظن أن في الحساب خطأ"],
    "language": "German", "code": "de-DE", "isArabic": False,
}
TEXT = {
    "kind": "message", "title": "رسالة من صاحب البيت", "about": "صاحب البيت يخبرك أن عاملًا سيأتي لإصلاح التدفئة ويسألك إن كنت موجودًا.",
    "text": "مرحبًا، يأتي العامل يوم الاثنين الساعة 9 لإصلاح التدفئة. هل تكون في البيت؟", "facts": [{"label": "الموعد", "value": "الاثنين، الساعة 9"}],
    "todo": "أجب إن كنت موجودًا يوم الاثنين.", "warning": "", "questions": ["كم يدوم الإصلاح عادة؟"], "replies": ["نعم، أكون موجودًا", "لا، أعمل ذلك اليوم"],
    "language": "Italian", "code": "it-IT", "isArabic": False,
}
ARABIC = {"kind": "message", "title": "", "about": "", "text": "نحب نبدّل الموعد لنهار الخميس", "isArabic": True, "language": "Arabic", "code": "ar"}


def answer(system, contents):
    last = contents[-1]["parts"]
    text = " ".join(p.get("text", "") for p in last)
    if "You write for a person" in system:
        if "into Italian" in system:
            return json.dumps({"out": "Vorrei spostare l'appuntamento a giovedì, se possibile.", "arabic": "أودّ نقل الموعد إلى يوم الخميس إن أمكن."}, ensure_ascii=False)
        return json.dumps({"out": "Guten Tag, ich möchte den Betrag gerne in drei Raten bezahlen. Ist das möglich?", "arabic": "مرحبًا، أودّ دفع المبلغ على ثلاثة أقساط. هل هذا ممكن؟"}, ensure_ascii=False)
    if "now ask about it" in system:
        return "نعم، غالبًا. أغلب شركات الكهرباء تقبل التقسيط إذا طلبته قبل 15 يناير. اضغط «رد عليه» وأكتب لك الطلب."
    if "Write down exactly" in system:
        return "نحب نخلص على مرات"
    if "interpreter" in system:
        if any("inlineData" in p for p in last):
            return json.dumps(BILL, ensure_ascii=False)
        return json.dumps(ARABIC if "نحب" in text else TEXT, ensure_ascii=False)
    return "ok"


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        system, contents = body["systemInstruction"]["parts"][0]["text"], body["contents"]
        out = answer(system, contents)
        for p in contents[-1]["parts"]:
            if "inlineData" in p:
                with open("/tmp/tj-sent." + p["inlineData"]["mimeType"].split("/")[1], "wb") as f:
                    f.write(base64.b64decode(p["inlineData"]["data"]))
        with open("/tmp/tj-mock.txt", "a") as f:
            f.write(f"{self.path} key={self.headers.get('x-goog-api-key')} turns={len(contents)} asked={[p.get('text', '<media>')[:80] for p in contents[-1]['parts']]} answered={out[:60]}\n")
        time.sleep(1.5)
        reply = json.dumps({"candidates": [{"content": {"parts": [{"text": out}]}}]}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(reply)))
        self.end_headers()
        self.wfile.write(reply)

    def do_GET(self):
        page = ("<html lang=de><meta name=viewport content='width=device-width'><body style='font:26px sans-serif;padding:24px;line-height:1.7'>"
                "<p>Bitte beachten Sie: Am Montag bleibt unser Geschäft wegen Inventur geschlossen. Abholungen sind ab Dienstag um neun Uhr wieder möglich. "
                "Wir bitten um Ihr Verständnis und wünschen Ihnen schöne Feiertage.</p></body></html>").encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(page)))
        self.end_headers()
        self.wfile.write(page)

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8099), Handler).serve_forever()
