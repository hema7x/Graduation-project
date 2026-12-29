import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import LocationMap from '../components/LocationMap'
import { api } from '../api/client'
import { PHOTO_TYPES, resizePhoto } from '../resizePhoto'
import { useLanguage } from '../context/Language'

const normalize = (text = '') => text.replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي')

export default function NewReport() {
  const { t, lang } = useLanguage()
  const [step, setStep] = useState(0)
  const [error, setError] = useState('')
  const [aiResult, setAiResult] = useState(null)
  const [analyzing, setAnalyzing] = useState(false)
  const [agreed, setAgreed] = useState(false)
  const [result, setResult] = useState(null)
  const latestPick = useRef(0)
  const [submitting, setSubmitting] = useState(false)
  const [governorates, setGovernorates] = useState([])
  const [form, setForm] = useState({
    photoUrl: '', position: null, address: '', landmark: '', title: '', description: '',
    governorate: null, district: '',
  })
  const update = (values) => setForm((old) => ({ ...old, ...values }))

  useEffect(() => {
    api('/governorates').then(setGovernorates).catch(() => {})
  }, [])

  const steps = [
    t('Photo', 'الصورة'), t('Details', 'التفاصيل'), t('AI check', 'فحص AI'),
    t('Duplicates', 'التكرار'), t('Review', 'المراجعة'), t('Done', 'تم'),
  ]
  const types = {
    ROAD_DAMAGE: t('Road damage (street potholes)', 'تلف الطرق (حفر الشوارع)'),
    WATER_LEAKAGE: t('Water leakage', 'تسرب المياه'),
    GARBAGE_ACCUMULATION: t('Garbage accumulation', 'تراكم القمامة'),
  }
  const detectedLabels = {
    pothole: t('Pothole', 'حفرة'),
    puddle: t('Puddle', 'بركة مياه'),
    garbage: t('Garbage', 'قمامة'),
  }

  async function analyzePhoto(photoUrl, position) {
    setAnalyzing(true)
    setAiResult(null)
    setError('')
    try {
      const photo = await fetch(photoUrl).then((response) => response.blob())
      const body = new FormData()
      body.append('photo', new File([photo], 'report-photo.jpg', { type: 'image/jpeg' }))
      body.append('latitude', String(position.lat))
      body.append('longitude', String(position.lng))
      body.append('placeNote', [form.landmark, form.title, form.description].filter(Boolean).join(' - '))
      const result = await api('/ai/analyze-image', { method: 'POST', body })
      setAiResult(result)
    } catch (err) {
      setError(err.message)
    } finally {
      setAnalyzing(false)
    }
  }

  async function choosePhoto(file) {
    if (!file) return
    setError('')
    try {
      update({ photoUrl: await resizePhoto(file, t) })
    } catch (err) {
      setError(err.message)
    }
  }

  async function pickLocation({ lat, lng }) {
    const pick = ++latestPick.current
    setError('')
    update({ position: { lat, lng }, address: `${lat.toFixed(5)}, ${lng.toFixed(5)}`, governorate: null, district: '' })
    const url = `https://nominatim.openstreetmap.org/reverse?format=json&addressdetails=1&lat=${lat}&lon=${lng}&accept-language=`
    try {
      const [shown, arabic] = await Promise.all([
        fetch(url + lang).then((res) => res.json()),
        fetch(url + 'ar').then((res) => res.json()),
      ])
      if (pick !== latestPick.current) return
      const state = normalize(arabic.address?.state)
      const governorate = governorates.find((g) => state.includes(normalize(g.nameAr)))
      update({
        address: shown.display_name || `${lat.toFixed(5)}, ${lng.toFixed(5)}`,
        governorate: governorate ?? null,
        district: shown.address?.city || shown.address?.town || shown.address?.county || '',
      })
      if (!governorate) setError(t('Choose a place inside an Egyptian governorate', 'اختاري مكان جوه محافظة مصرية'))
    } catch {
      if (pick !== latestPick.current) return
      setError(t('Could not get the address name', 'معرفناش نجيب اسم العنوان'))
    }
  }

  function useMyLocation() {
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => pickLocation({ lat: coords.latitude, lng: coords.longitude }),
      () => setError(t('Location access was denied. Choose on the map.', 'تم رفض الوصول للموقع. اختاري من الخريطة.')),
    )
  }

  async function submit() {
    setSubmitting(true)
    setError('')
    try {
      const photo = await fetch(form.photoUrl).then((response) => response.blob())
      const body = new FormData()
      body.append('data', new Blob([JSON.stringify({
        issueType: aiResult.issueType,
        analysisId: aiResult.analysisId,
        latitude: form.position.lat,
        longitude: form.position.lng,
        governorateId: form.governorate.id,
        district: form.district || form.governorate.nameEn,
        streetOrLandmark: (form.landmark || form.address).slice(0, 255),
        title: form.title.slice(0, 150) || null,
        description: form.description || null,
      })], { type: 'application/json' }))
      body.append('photo', new File([photo], 'report-photo.jpg', { type: 'image/jpeg' }))
      setResult(await api('/reports', { method: 'POST', body }))
      setStep(5)
    } catch (err) {
      setError(err.message)
    } finally {
      setSubmitting(false)
    }
  }

  const canContinue = [form.photoUrl, form.position && form.governorate, aiResult?.issueType, true, agreed][step]
  const card = 'space-y-4 rounded-2xl border border-slate-200 bg-white p-6'
  const outline = 'cursor-pointer rounded-xl border border-slate-200 px-4 py-2 text-sm font-semibold'
  const primary = 'cursor-pointer rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white disabled:opacity-50'

  return (
    <div className="mx-auto max-w-3xl space-y-5">
      <h1 className="text-2xl font-extrabold">{t('New report', 'بلاغ جديد')}</h1>
      <ol className="flex flex-wrap gap-4 text-sm">
        {steps.map((label, i) => (
          <li key={label} className="flex items-center gap-2">
            <span className={`flex size-8 items-center justify-center rounded-full border-2 ${i < step ? 'border-brand bg-brand text-white' : i === step ? 'border-brand text-brand' : 'border-slate-200'}`}>
              {i < step ? '✓' : i + 1}
            </span>
            {label}
          </li>
        ))}
      </ol>

      <section className={card}>
        {step === 0 && (
          <>
            <h3 className="font-bold">{t('Add a photo of the problem', 'ضيفي صورة للمشكلة')}</h3>
            {form.photoUrl && <img src={form.photoUrl} alt="" className="max-h-80 rounded-xl" />}
            <div className="flex gap-3">
              <label className={outline}>
                {form.photoUrl ? t('Replace', 'تغيير') : t('Choose a photo', 'اختاري صورة')}
                <input type="file" accept={PHOTO_TYPES} hidden
                  onChange={(e) => { choosePhoto(e.target.files[0]); e.target.value = '' }} />
              </label>
              {form.photoUrl && (
                <button className={outline} onClick={() => update({ photoUrl: '' })}>{t('Remove', 'مسح')}</button>
              )}
            </div>
          </>
        )}

        {step === 1 && (
          <>
            <h3 className="font-bold">{t('Tell us about the problem', 'احكيلنا عن المشكلة')}</h3>
            <button className={outline} onClick={useMyLocation}>{t('Use my current location', 'استخدمي موقعي الحالي')}</button>
            <p className="text-sm">{t('Or click the map to place a pin', 'أو اضغطي على الخريطة')}</p>
            <LocationMap position={form.position} onPick={pickLocation} />
            {form.address && <p className="text-sm text-brand">{form.address}</p>}
            {form.governorate && (
              <p className="text-sm font-semibold">{t('Governorate', 'المحافظة')}: {t(form.governorate.nameEn, form.governorate.nameAr)}</p>
            )}
            <input className="input" maxLength={255} placeholder={t('Landmark, for example: in front of a hospital (optional)', 'علامة مميزة، مثلًا: قدام مستشفى (اختياري)')}
              value={form.landmark} onChange={(e) => update({ landmark: e.target.value })} />
            <input className="input" maxLength={150} placeholder={t('Title (optional)', 'العنوان (اختياري)')}
              value={form.title} onChange={(e) => update({ title: e.target.value })} />
            <textarea className="input" rows={4} maxLength={500} placeholder={t('Description (optional)', 'الوصف (اختياري)')}
              value={form.description} onChange={(e) => update({ description: e.target.value })} />
            <p className="text-end text-xs text-slate-500">{form.description.length}/500</p>
          </>
        )}

        {step === 2 && (
          <>
            <div className="flex items-center justify-between">
              <h3 className="font-bold">{t('AI check', 'فحص AI')}</h3>
              <span className="rounded-full bg-teal-100 px-3 py-1 text-xs font-bold text-brand">✣ AI · {analyzing ? t('Analyzing', 'جاري التحليل') : 'YOLOv8'}</span>
            </div>
            <div className="space-y-4 rounded-2xl border border-slate-200 p-4">
              <img src={form.photoUrl} alt="" className="max-h-80 w-full rounded-xl object-contain" />
              {analyzing && <p className="text-sm text-slate-500">{t('Analyzing your photo…', 'جاري تحليل الصورة…')}</p>}
              {aiResult && (
                <>
                  <div className="grid gap-4 sm:grid-cols-2">
                    <div>
                      <p className="text-xs text-slate-500">{t('Detected class', 'الفئة المكتشفة')}</p>
                      <p className="font-semibold">{detectedLabels[aiResult.detectedClass] || aiResult.detectedClass}</p>
                    </div>
                    <div>
                      <p className="text-xs text-slate-500">{t('Mapped category', 'التصنيف المقابل')}</p>
                      <p className="font-semibold">{types[aiResult.issueType]}</p>
                    </div>
                    <div>
                      <p className="text-xs text-slate-500">{t('Confidence', 'نسبة الثقة')}</p>
                      <p className="text-lg font-bold">{Math.round(Number(aiResult.confidence) * 100)}%</p>
                      <p className="text-xs text-slate-500">{t('How sure the AI is about the problem type', 'مدى تأكد الذكاء الاصطناعي من نوع المشكلة')}</p>
                    </div>
                    <div>
                      <p className="text-xs text-slate-500">{t('Severity score', 'درجة الخطورة')}</p>
                      <p className="text-lg font-bold">
                        {aiResult.severityScore == null ? '—' : <>{aiResult.severityScore}<span className="ms-1 text-sm font-normal text-slate-500">/100</span></>}
                      </p>
                      <p className="text-xs text-slate-500">{t('Based on the type, its size and nearby vital places', 'حسب النوع والحجم والقرب من مكان حيوي')}</p>
                    </div>
                  </div>
                  <div className="border-t border-slate-200 pt-3">
                    <span className="rounded-full bg-teal-100 px-3 py-1 text-xs font-bold text-brand">✣ YOLOv8</span>
                  </div>
                </>
              )}
              {!analyzing && !aiResult && (
                <button type="button" className={outline} onClick={() => analyzePhoto(form.photoUrl, form.position)}>
                  {t('Try AI analysis again', 'إعادة تحليل الصورة')}
                </button>
              )}
            </div>
          </>
        )}

        {step === 3 && (
          <>
            <h3 className="font-bold">{t('Duplicate check', 'فحص التكرار')}</h3>
            {aiResult?.duplicate ? (
              <p className="rounded-xl bg-amber-50 p-4 text-sm text-amber-800">
                {t('This looks like a confirmed duplicate. Submitting will support the existing report instead of creating another one.',
                  'البلاغ ده مطابق لبلاغ موجود. إرساله هيضيف دعم للبلاغ الموجود بدل إنشاء بلاغ جديد.')}
              </p>
            ) : aiResult?.possibleDuplicate ? (
              <p className="rounded-xl bg-amber-50 p-4 text-sm text-amber-800">
                {t('A similar report may exist. The AI could not confirm an exact duplicate; this report can still be submitted.',
                  'ممكن يكون فيه بلاغ مشابه، لكن الـ AI ما أكدش إنه مكرر. تقدر تبعت البلاغ عادي.')}
              </p>
            ) : (
              <p className="rounded-xl bg-emerald-50 p-4 text-sm text-emerald-800">
                {t('No matching report was found nearby.', 'ملقيناش بلاغ مطابق قريب من المكان ده.')}
              </p>
            )}
          </>
        )}

        {step === 4 && (
          <>
            <h3 className="font-bold">{t('Review your report', 'راجعي البلاغ')}</h3>
            <img src={form.photoUrl} alt="" className="size-24 rounded-xl object-cover" />
            <button className={outline} onClick={() => setStep(0)}>{t('Edit photo', 'تعديل الصورة')}</button>
            <p className="font-semibold">{aiResult && types[aiResult.issueType]}</p>
            <p className="text-sm">{form.address}</p>
            <p className="text-sm text-slate-500">{form.description || t('No description provided', 'مفيش وصف')}</p>
            <button className={outline} onClick={() => setStep(1)}>{t('Edit details', 'تعديل التفاصيل')}</button>
            <label className="flex gap-2 text-sm">
              <input type="checkbox" checked={agreed} onChange={(e) => setAgreed(e.target.checked)} />
              {t('I confirm this report is genuine', 'أؤكد إن البلاغ حقيقي')}
            </label>
          </>
        )}

        {step === 5 && (
          <div className="space-y-4 text-center">
            <p className="text-5xl text-emerald-600">✓</p>
            <h3 className="text-2xl font-bold">
              {result.supportAdded ? t('Support added', 'تم إضافة دعمك') : result.duplicate ? t('Already reported', 'بلّغت عنها قبل كده') : t('Report submitted', 'تم إرسال البلاغ')}
            </h3>
            <p className="font-bold">{result.code}</p>
            <p className="text-sm text-orange-600">
              {result.duplicate && !result.supportAdded
                ? t('You already reported this problem, so no new report was created.', 'إنت بلّغت عن المشكلة دي قبل كده، فما اتعملش بلاغ جديد.')
                : result.duplicate ? t('This problem was already reported, so we added your support to it.', 'المشكلة دي متبلغ عنها قبل كده، فضفنا دعمك للبلاغ الموجود.')
                : t('Under review', 'قيد المراجعة')}
            </p>
            <Link to="/citizen" className={`inline-block ${primary}`}>{t('Back to dashboard', 'رجوع للرئيسية')}</Link>
          </div>
        )}

        {error && <p role="alert" className="form-error">{error}</p>}

        {step < 5 && (
          <div className="flex justify-between border-t border-slate-100 pt-4">
            <button className={outline} disabled={step === 0} onClick={() => setStep(step - 1)}>{t('Back', 'رجوع')}</button>
            <button className={primary} disabled={!canContinue || submitting || analyzing} onClick={() => {
              if (step === 4) submit()
              else if (step === 1) {
                setStep(2)
                analyzePhoto(form.photoUrl, form.position)
              } else setStep(step + 1)
            }}>
              {submitting ? t('Submitting…', 'جاري الإرسال…') : step === 4 ? t('Submit report', 'إرسال البلاغ') : t('Next', 'التالي')}
            </button>
          </div>
        )}
      </section>
    </div>
  )
}
