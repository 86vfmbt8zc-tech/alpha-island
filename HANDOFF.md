# الجزيرة (alpha-island) — دليل الاستلام

تطبيق iOS أصلي (Swift / SwiftUI) لأمين، يعرض أدوات حية في الـ Dynamic Island وشاشة القفل.
اسم التطبيق على الهاتف: «الجزيرة». الهاتف: iPhone 16 Pro Max، iOS 26، بالعربية.

## كيف يُبنى (لا يوجد Mac)
- المشروع يُولَّد بـ XcodeGen من `project.yml` (لا يوجد ملف .xcodeproj في المستودع).
- أي push إلى `main` يشغّل `.github/workflows/build.yml` على `macos-latest`:
  XcodeGen ← xcodebuild بدون توقيع ← `AlphaIsland.ipa` ← Release باسم `build-N`.
- رابط التحميل: `https://github.com/86vfmbt8zc-tech/alpha-island/releases/download/build-N/AlphaIsland.ipa`
- أمين يحمّل الـ IPA ويوقّعه ويثبّته بـ eSign على هاتفه. لا يوجد حساب Apple Developer.
- البناء يشتغل على ماكين بالتوازي (macos-latest و macos-15-intel)، أول واحد يكمّل ينشر الـ Release والثاني يتخطى. إذا فشل الاثنان بـ «not acquired by Runner» أعد التشغيل.
- لتعديل لا يحتاج بناء أضف `[skip ci]` في رسالة الـ commit.

## الملفات
| الملف | الدور |
|---|---|
| `project.yml` | الأهداف (التطبيق + Widget Extension)، الأذونات في Info.plist، اسم التطبيق |
| `Shared/AlphaActivity.swift` | `AlphaAttributes.ContentState` (بيانات الجزيرة)، الألوان، أزرار Zapier و`RunZapIntent` |
| `Widget/AlphaLiveActivity.swift` | تصميم الجزيرة وشاشة القفل: بطاقة لكل أداة (`NetworkCard`, `ChargeCard`, `NoiseCard`, `GuardCard`, `CompassCard`, `GenericCard`) |
| `App/AlphaIslandApp.swift` | `Hub` (يحدّث كل الأدوات كل ثانية ويدفع الأداة المختارة للجزيرة) + كل الشاشات بنمط الإعدادات |
| `App/Tools/Tools.swift` | منطق الأدوات: الشحن، الحارس، الشبكة، الضجيج، البوصلة، NFC، Zapier |
| `App/Tools/AudioHub.swift` | الميكروفون (قياس الضجيج + إبقاء التطبيق حيًا في الخلفية) والصفارة |
| `App/PowerSource.swift` | قراءة IOKit الخاصة: نسبة 1%، واط الشاحن، الوقت للامتلاء |

## كيف تعمل الجزيرة
- Live Activity واحدة فقط. المستخدم يختار أداة واحدة لها (Picker في الرئيسية أو زر في كل أداة).
- كل أداة تُرجع `island: AlphaAttributes.ContentState`. الحقل `kind` يحدد أي بطاقة تُرسم.
- الرسوم البيانية تأتي في `series` و`series2` (قيم بين 0 و1)، والأرقام في `number`/`number2`، والنصوص في `label1`/`label2`.
- التطبيق يبقى حيًا في الخلفية لأن الميكروفون شغال (`UIBackgroundModes: audio`).

## إضافة أداة جديدة
1. أضف حالة في `ToolID` (العنوان بالعربية، رمز SF Symbol، اللون).
2. أنشئ class يطبق `IslandTool` في `App/Tools/`.
3. أضفه في `Hub` و`tool(_:)` والقائمة في `HomeView`، واعمل له شاشة.
4. أضف بطاقة في `ExpandedCard` داخل الـ Widget.

## قواعد أمين
- كل نص ظاهر بالعربية الفصحى البسيطة (حتى الوحدات: واط، ديسيبل، ك.ب/ث).
- شكل iOS أصلي: أيقونات Apple، نمط الإعدادات، يمين لليسار.
- اعرض الخطة واسأل قبل البناء. الرد عليه باللهجة التونسية، قصير.
- بعد كل بناء أعطه رابط الـ IPA واطلب سكرين من الجزيرة.

## الحدود
- لا Push notifications (تحتاج حساب Apple Developer).
- Apple لا تسمح بحركة مستمرة داخل الجزيرة، التحديث من التطبيق كل ثانية.
- NFC قد لا يعمل حسب صلاحيات شهادة eSign.

## الحالة الآن (build-8، 16 ديسمبر 2026)
- يعمل: الشبكة (أيقونة واي فاي/خلوي)، الشحن، الضجيج، البوصلة، الحارس.
- المطلوب التالي: رفع جودة تصميم البطاقات لمستوى صور الإلهام التي أرسلها أمين
  (تدرجات لونية، شبكة رفيعة خلف الرسوم، أرقام كبيرة عريضة، عناوين صغيرة، توهج خفيف)،
  ومراجعة كل أداة بسكرين من الهاتف.
