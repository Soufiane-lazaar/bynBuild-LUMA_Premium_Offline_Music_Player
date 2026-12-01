import { useMemo } from "react";
import { ZIP_BASE64 } from "./zipData";

const files = [
  ".github/workflows/build.yml",
  "lib/main.dart",
  "pubspec.yaml",
  ".gitignore",
];

const features = [
  "تشغيل ملفات الصوت من جهازك (بدون إنترنت وبدون صلاحيات خطرة)",
  "تشغيل / إيقاف / التالي / السابق مع شريط تقدّم وصوت",
  "عشوائي وتكرار (إيقاف – الكل – أغنية واحدة)",
  "المفضلة والبحث وحذف الأغاني من المكتبة",
  "حفظ المكتبة والمفضلة بين مرّات التشغيل",
  "واجهة داكنة عصرية تدعم RTL والعربية",
];

export default function App() {
  const url = useMemo(() => {
    const bin = atob(ZIP_BASE64);
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    return URL.createObjectURL(new Blob([bytes], { type: "application/zip" }));
  }, []);

  return (
    <div
      dir="rtl"
      className="min-h-screen bg-gradient-to-b from-[#2a1520] to-[#111116] text-white flex items-center justify-center p-5"
    >
      <div className="w-full max-w-4xl grid md:grid-cols-2 gap-8 items-center">
        <div>
          <h1 className="text-4xl font-extrabold mb-3">مشغل الموسيقى</h1>
          <p className="text-white/60 mb-6">
            مشروع Flutter كامل جاهز للبناء عبر GitHub Actions وإخراج ملف APK.
          </p>

          <a
            href={url}
            download="music_player_flutter.zip"
            className="inline-flex items-center gap-2 rounded-full bg-gradient-to-l from-[#e5384f] to-[#9e1b35] px-7 py-3 font-bold shadow-lg shadow-[#e5384f]/30 hover:scale-105 transition"
          >
            ⬇️ تنزيل المشروع (ZIP)
          </a>

          <ul className="mt-8 space-y-2 text-white/80 text-sm">
            {features.map((f) => (
              <li key={f} className="flex gap-2">
                <span className="text-[#ff6b80]">●</span>
                {f}
              </li>
            ))}
          </ul>

          <div className="mt-8 rounded-2xl bg-white/5 p-4 text-sm">
            <p className="font-bold mb-2">محتويات الـ ZIP (في الجذر):</p>
            <ul dir="ltr" className="text-left font-mono text-white/70 space-y-1">
              {files.map((f) => (
                <li key={f}>{f}</li>
              ))}
            </ul>
            <p className="mt-3 text-white/50">
              ارفع محتويات الـ ZIP إلى مستودع GitHub، ثم من تبويب Actions حمّل ملف
              <span dir="ltr"> music-player-apk </span>.
            </p>
          </div>
        </div>

        <div className="flex justify-center">
          <div className="w-[270px] rounded-[2.5rem] border border-white/15 bg-white/5 p-4 backdrop-blur shadow-2xl">
            <p className="text-center text-xs text-white/40 mb-3">معاينة تصميم الشاشة</p>
            <div className="aspect-square rounded-3xl bg-gradient-to-tr from-[#ff9a5a] to-[#4a1d6b] flex items-center justify-center text-7xl shadow-xl">
              🎵
            </div>
            <div className="mt-5 flex items-center justify-between">
              <div>
                <p className="font-extrabold text-lg">اسم الأغنية</p>
                <p className="text-white/50 text-xs">من ملفات جهازك</p>
              </div>
              <span className="text-amber-400 text-xl">★</span>
            </div>
            <div className="mt-4 h-1 rounded bg-white/20">
              <div className="h-1 w-2/5 rounded bg-white" />
            </div>
            <div dir="ltr" className="mt-5 flex items-center justify-between text-2xl">
              <span className="text-white/50">⇄</span>
              <span>⏮</span>
              <span className="h-14 w-14 rounded-full bg-white text-black flex items-center justify-center text-xl">
                ▶
              </span>
              <span>⏭</span>
              <span className="text-white/50">⟲</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
