# دليل تشغيل وتصدير لعبة عبقرينو (Godot 4 → Android APK)

## 1. تشغيل اللعبة على الكمبيوتر
1. حمّل **Godot 4.3+** (النسخة القياسية Standard) من: https://godotengine.org/download
2. افتح Godot واضغط **Import**.
3. اختر الملف: `project.godot` داخل مجلد `godot_abqareno`.
4. اضغط **F5** لتشغيل اللعبة وتجربة المراحل الـ 5 (تعمل بالكيبورد + أزرار اللمس على الشاشة).

---

## 2. تصدير اللعبة إلى Android (APK)
1. **ثبّت متطلبات الأندرويد (مرة واحدة فقط):**
   - **OpenJDK 17** (مثل Adoptium Temurin JDK 17).
   - **Android Studio** (ثم من SDK Manager ثبّت Android SDK Platform و Command-line Tools).
2. **ثبّت قوالب التصدير داخل Godot:**
   - من القائمة العلوية: **Editor → Manage Export Templates → Download and Install**.
3. **اربط مسار Android SDK في Godot:**
   - من القائمة: **Editor → Editor Settings → Export → Android**:
     - حدد مسار **Java SDK Path** (مجلد JDK 17).
     - حدد مسار **Android SDK Path** (عادة `C:\Users\<اسمك>\AppData\Local\Android\Sdk`).
4. **أنشئ ملف APK:**
   - من القائمة: **Project → Export → Add... → Android**.
   - تأكد من تفعيل **arm64-v8a** (والوضع الأفقي Landscape مضبوط تلقائياً في المشروع).
   - اضغط **Export Project...** واحفظ ملف `abqareno.apk` وانقله لموبايلك لتثبيته وتجربته!
