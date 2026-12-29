import { Sparkles } from 'lucide-react'
import { useLanguage } from '../context/Language'

const opinions = {
  LOOKS_FIXED: ['bg-emerald-50 text-emerald-700', 'Fixed', 'اتصلحت',
    'The problem no longer appears in the after photo.', 'المشكلة مش ظاهرة في صورة بعد الإصلاح.'],
  PROBLEM_STILL_VISIBLE: ['bg-red-50 text-red-700', 'Not fixed', 'ما اتصلحتش',
    'The problem still appears in the after photo.', 'المشكلة لسه ظاهرة في صورة بعد الإصلاح.'],
  SAME_PHOTO: ['bg-red-50 text-red-700', 'Not fixed', 'ما اتصلحتش',
    'The after photo looks the same as the before photo.', 'صورة بعد الإصلاح شكلها نفس صورة قبل الإصلاح.'],
  NEEDS_REVIEW: ['bg-amber-50 text-amber-800', 'Needs review', 'محتاجة مراجعة',
    'The AI could not decide. Compare the photos yourself.', 'الـ AI ما قدرش يحدد. قارن الصورتين بنفسك.'],
}
const unavailable = ['bg-slate-100 text-slate-600', 'Not available', 'مش متاح',
  'There is no AI opinion for this photo. Compare the photos yourself.', 'مفيش رأي من الـ AI للصورة دي. قارن الصورتين بنفسك.']

/** The photos before and after a repair side by side, with the AI's opinion under them. */
export default function RepairComparison({ before, after, decision, repairScore, checking = false, hint }) {
  const { t, lang } = useLanguage()
  const [colors, en, ar, detailsEn, detailsAr] = opinions[decision] ?? unavailable
  const percent = repairScore == null
    ? t('Not available', 'مش متاحة')
    : `${Number(repairScore).toLocaleString(lang === 'ar' ? 'ar-EG' : 'en-GB', { maximumFractionDigits: 1 })}%`

  return (
    <div className="space-y-4 rounded-2xl border border-teal-200 bg-teal-50/40 p-4">
      <div className="flex items-center justify-between gap-3">
        <h4 className="text-sm font-bold">{t('AI repair check', 'فحص الإصلاح بالـ AI')}</h4>
        <span className="flex items-center gap-1 rounded-full bg-brand px-3 py-1 text-xs font-semibold text-white">
          <Sparkles size={12} /> YOLOv8 + CLIP
        </span>
      </div>
      <div className="grid gap-3 sm:grid-cols-2">
        {[[t('Before', 'قبل'), before], [t('After', 'بعد'), after]].map(([label, src]) => (
          <div key={label} className="relative overflow-hidden rounded-xl bg-slate-100">
            <span className="absolute start-3 top-3 rounded-full bg-navy px-3 py-1 text-xs font-semibold text-white">{label}</span>
            {src && <img src={src} alt={label} className="h-56 w-full object-cover" />}
          </div>
        ))}
      </div>
      <div role="status" className="space-y-1 text-sm">
        {checking ? <p>{t('Comparing the two photos…', 'بنقارن الصورتين…')}</p> : (
          <>
            <p className="flex flex-wrap items-center gap-3">
              <b>{t('Repaired', 'نسبة التصليح')}: {percent}</b>
              <span className={`rounded-full px-3 py-1 text-xs font-semibold ${colors}`}>{t(en, ar)}</span>
            </p>
            <p>{t(detailsEn, detailsAr)}</p>
          </>
        )}
        {hint && <p className="text-xs text-slate-500">{hint}</p>}
      </div>
    </div>
  )
}
