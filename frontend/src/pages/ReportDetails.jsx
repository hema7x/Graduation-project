import { useCallback, useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { Copy, Info, MapPin, Star, Upload } from 'lucide-react'
import { api, getSession } from '../api/client'
import Modal from '../components/Modal'
import RepairComparison from '../components/RepairComparison'
import { PHOTO_TYPES, resizePhoto } from '../resizePhoto'
import { useLanguage } from '../context/Language'
import { issueLabels, priorityLabels, statusColors, statusLabels } from '../labels'

const reached = { UNDER_REVIEW: 2, RETURNED_TO_ADMIN: 2, ASSIGNED: 3, IN_PROGRESS: 4, PENDING_VERIFICATION: 5, AWAITING_CONFIRMATION: 6, RESOLVED: 7 }
const bases = { CITIZEN: '/citizen/reports', MAINTENANCE: '/maintenance/tasks', ADMIN: '/admin/reports', WORKER: '/worker/reports' }
const priorityColors = { HIGH: '#dc2626', MEDIUM: '#d97706', LOW: '#059669' }

export default function ReportDetails() {
  const { code } = useParams()
  const { t, lang } = useLanguage()
  const user = getSession().user
  const role = user.role
  const [report, setReport] = useState()
  const [teams, setTeams] = useState([])
  const [loading, setLoading] = useState(true)
  const [toast, setToast] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const [decision, setDecision] = useState('valid')
  const [priority, setPriority] = useState('')
  const [teamId, setTeamId] = useState('')
  const [note, setNote] = useState('')
  const [fixed, setFixed] = useState(null)
  const [workNote, setWorkNote] = useState('')
  const [workPhoto, setWorkPhoto] = useState('')
  // The AI's opinion on workPhoto. Null while it is comparing, empty when it could not.
  const [workCheck, setWorkCheck] = useState(null)
  const [returnReason, setReturnReason] = useState('')
  const [dialog, setDialog] = useState(null)
  const [stars, setStars] = useState(0)
  const [comment, setComment] = useState('')

  const load = useCallback(
    () => api(`/reports/${code}`).then(setReport).catch(() => {}).finally(() => setLoading(false)),
    [code],
  )
  useEffect(() => { load() }, [load])
  useEffect(() => {
    if (role === 'ADMIN' || role === 'WORKER') api('/admin/teams')
      .then((all) => setTeams(all.filter((x) => x.memberRole === 'MAINTENANCE'))).catch(() => {})
  }, [role])

  const reportId = report?.id
  useEffect(() => {
    if (!workPhoto || !reportId) return
    let replaced = false
    const body = new FormData()
    body.append('photo', toFile(workPhoto))
    api(`/maintenance/tasks/${reportId}/repair-check`, { method: 'POST', body })
      .catch(() => ({}))
      .then((check) => { if (!replaced) setWorkCheck(check) })
    return () => { replaced = true }
  }, [workPhoto, reportId])

  function notify(message) {
    setToast(message)
    setTimeout(() => setToast(''), 3000)
  }

  async function run(path, body, message) {
    setBusy(true)
    setError('')
    try {
      await api(path, { method: 'POST', body })
      setDialog(null)
      notify(message)
      await load()
    } catch (err) {
      setError(err.message)
      // Someone else changed the report first: show where it stands now.
      if (err.status === 409) await load()
    } finally {
      setBusy(false)
    }
  }

  async function choosePhoto(file) {
    if (!file) return
    setError('')
    try {
      const photo = await resizePhoto(file, t)
      if (photo === workPhoto) return
      setWorkCheck(null)
      setWorkPhoto(photo)
    } catch (err) {
      setError(err.message)
    }
  }

  function submitWork() {
    if (!workPhoto) return setError(t('Please add an after photo', 'ضيفي صورة بعد الإصلاح'))
    if (!workNote.trim()) return setError(t('Please add a work note', 'اكتبي ملاحظة الشغل'))
    sendResult({ fixed: true, note: workNote }, t('Submitted for verification', 'تم الإرسال للتحقق'), toFile(workPhoto))
  }

  function returnToAdmin() {
    if (!returnReason.trim()) return setError(t('Please write why it could not be fixed', 'اكتب سبب عدم الإصلاح'))
    sendResult({ fixed: false, note: returnReason.trim() }, t('Returned to admin', 'تم إرجاع البلاغ للأدمن'))
  }

  function sendResult(data, message, photo) {
    const body = new FormData()
    body.append('data', new Blob([JSON.stringify(data)], { type: 'application/json' }))
    if (photo) body.append('photo', photo)
    run(`/maintenance/tasks/${report.id}/resolution`, body, message)
  }

  // The admin's choice, otherwise a team of the report's type, preferably one that has members.
  const matchingTeams = teams.filter((x) => x.issueType === report?.issueType)
  const chosenTeam = teams.find((x) => x.id === Number(teamId))
    ?? matchingTeams.find((x) => x.membersCount > 0) ?? matchingTeams[0]

  function submitReview() {
    const valid = decision === 'valid'
    if (valid && !chosenTeam) return setError(t('Choose a team', 'اختاري فريق'))
    run(`/admin/reports/${report.id}/review`, { valid, priority: priority || report.priority, teamId: chosenTeam?.id, note },
      valid ? t('Assigned to team', 'تم التعيين للفريق') : t('Report rejected', 'تم رفض البلاغ'))
  }

  function copyAddress() {
    navigator.clipboard?.writeText(report.streetOrLandmark).then(() => notify(t('Address copied', 'تم نسخ العنوان')))
  }

  if (loading) return <p>{t('Loading…', 'جاري التحميل…')}</p>
  if (!report) return <p>{t('Report not found', 'البلاغ غير موجود')}</p>

  const done = reached[report.status] ?? 2
  const color = statusColors[report.status]
  const reportManager = role === 'ADMIN' || role === 'WORKER'
  const narrow = !reportManager
  const fmt = (date) => (date ? new Date(date).toLocaleString(lang === 'ar' ? 'ar-EG' : 'en-GB', { dateStyle: 'medium', timeStyle: 'short' }) : '')
  const card = 'rounded-2xl border border-slate-200 bg-white p-6'
  const outline = 'cursor-pointer rounded-xl border border-slate-200 px-5 py-3 text-sm font-semibold'
  const primary = 'cursor-pointer rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white disabled:opacity-50'
  const pick = (active, tone) => `${outline} ${active ? tone : ''}`

  // The latest entry wins: a report can be assigned or returned more than once.
  const latest = (status) => report.timeline?.findLast((entry) => entry.status === status)
  const returned = latest('RETURNED_TO_ADMIN')
  const reviewNote = latest('ASSIGNED')?.note ?? report.reviewNote
  const stages = [
    [t('Received', 'تم الاستلام'), report.createdAt],
    [t('AI checked', 'فحص AI'), report.createdAt],
    [t('Under review', 'قيد المراجعة'), report.createdAt],
    [t('Assigned', 'تم التعيين'), latest('ASSIGNED')?.changedAt ?? report.assignedAt],
    [t('In progress', 'قيد التنفيذ'), latest('IN_PROGRESS')?.changedAt ?? report.startedAt],
    [t('Pending verification', 'في انتظار التحقق'), report.resolution?.submittedAt],
    [role === 'CITIZEN' ? t('Ready for your review', 'جاهز لمراجعتك') : t('Verified, awaiting citizen confirmation', 'تم التحقق، في انتظار تأكيد المواطن'), latest('AWAITING_CONFIRMATION')?.changedAt ?? report.verifiedAt],
    [t('Resolved', 'تم الحل'), latest('RESOLVED')?.changedAt ?? report.resolvedAt],
  ]

  const photos = (
    <div className="grid gap-4 sm:grid-cols-2">
      {[[t('Before', 'قبل'), report.photoUrl], [t('After', 'بعد'), report.resolution?.photoUrl]].map(([label, src]) => (
        <div key={label} className="relative overflow-hidden rounded-xl bg-slate-100">
          <span className="absolute start-3 top-3 rounded-full bg-navy px-3 py-1 text-xs font-semibold text-white">{label}</span>
          {src && <img src={src} alt={label} className="h-56 w-full object-cover" />}
        </div>
      ))}
    </div>
  )

  const repairComparison = (hint) => (
    <RepairComparison before={report.photoUrl} after={report.resolution?.photoUrl}
      decision={report.resolution?.aiDecision} repairScore={report.resolution?.aiRepairScore} hint={hint} />
  )

  const details = [
    [t('Citizen', 'المواطن'), report.citizenName],
    [t('Category', 'النوع'), t(...issueLabels[report.issueType])],
    [t('Priority', 'الأولوية'), report.priorityScore == null
      ? t(...priorityLabels[report.priority])
      : `${t(...priorityLabels[report.priority])} · ${Number(report.priorityScore).toLocaleString(lang === 'ar' ? 'ar-EG' : 'en-GB', { maximumFractionDigits: 1 })}/100`],
    [t('Confidence', 'نسبة الثقة'), report.aiAssessment?.confidence == null
      ? null
      : `${(Number(report.aiAssessment.confidence) * 100).toLocaleString(lang === 'ar' ? 'ar-EG' : 'en-GB', { maximumFractionDigits: 1 })}%`],
    [t('Severity score', 'درجة الخطورة'), report.aiAssessment?.severityScore == null
      ? null
      : `${Number(report.aiAssessment.severityScore).toLocaleString(lang === 'ar' ? 'ar-EG' : 'en-GB')}/100`],
    [t('Team', 'الفريق'), report.teamName],
    [t('Date', 'التاريخ'), fmt(report.createdAt)],
    [t('Coordinates', 'الإحداثيات'), `${report.lat?.toFixed(5)}, ${report.lng?.toFixed(5)}`],
  ]

  return (
    <div className={`space-y-5 ${narrow ? 'mx-auto max-w-3xl' : ''}`}>
      <nav className="text-sm text-slate-500">
        <Link to={bases[role]}>{role === 'MAINTENANCE' ? t('My tasks', 'مهامي') : role === 'CITIZEN' ? t('My reports', 'بلاغاتي') : t('Reports', 'البلاغات')}</Link> / {report.code}
      </nav>

      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold">{t(...issueLabels[report.issueType])}</h1>
          <p className="text-slate-500">{report.code}</p>
        </div>
        <div className="flex gap-2 text-xs font-semibold">
          <span className="rounded-full px-3 py-1" style={{ color: priorityColors[report.priority], backgroundColor: `${priorityColors[report.priority]}1a` }}>
            {t(...priorityLabels[report.priority])}
            {report.priorityScore != null && ` · ${Number(report.priorityScore).toLocaleString(lang === 'ar' ? 'ar-EG' : 'en-GB', { maximumFractionDigits: 1 })}/100`}
          </span>
          <span className="rounded-full px-3 py-1" style={{ color, backgroundColor: `${color}1a` }}>● {t(...statusLabels[report.status])}</span>
        </div>
      </div>

      {error && !dialog && <p role="alert" className="form-error sticky top-3 z-[1500]">{error}</p>}

      <div className={narrow ? 'space-y-5' : 'grid gap-5 lg:grid-cols-3'}>
        <div className={`space-y-5 ${narrow ? '' : 'lg:col-span-2'}`}>
          {role === 'MAINTENANCE' && report.status === 'ASSIGNED' && (
            <section className={`${card} border-blue-200`}>
              <button disabled={busy} onClick={() => run(`/maintenance/tasks/${report.id}/start`, undefined, t('Assignment accepted', 'تم قبول المهمة'))} className={`${primary} w-full`}>
                {t('Accept assignment', 'قبول المهمة')}
              </button>
            </section>
          )}

          {role === 'MAINTENANCE' && report.status === 'IN_PROGRESS' && (
            <section className={`${card} space-y-4 border-purple-300`}>
              <h3 className="font-bold">{t('Log work', 'تسجيل الشغل')}</h3>
              <p className="text-sm">{t('Is it fixed?', 'هل اتصلحت؟')}</p>
              <div className="grid grid-cols-2 gap-3">
                <button onClick={() => setFixed(true)} className={pick(fixed === true, 'border-brand bg-teal-50 text-brand')}>{t('Yes', 'أيوه')}</button>
                <button onClick={() => setFixed(false)} className={pick(fixed === false, 'border-brand bg-teal-50 text-brand')}>{t('No', 'لأ')}</button>
              </div>
              {fixed === false && (
                <>
                  <p className="flex items-center gap-2 rounded-xl bg-blue-50 p-4 text-sm text-blue-700">
                    <Info size={18} className="shrink-0" /> {t('Return the task only if your team cannot fix it. If the work is not finished yet, leave the task in progress.', 'رجّع المهمة بس لو فريقك مش هيقدر يصلحها. لو الشغل لسه ما خلصش، سيبها قيد التنفيذ.')}
                  </p>
                  <label className="block text-sm">
                    {t('Why could it not be fixed?', 'ليه ما اتصلحتش؟')} <span className="text-red-500">*</span>
                    <textarea className="input" rows={3} maxLength={255} value={returnReason} onChange={(e) => setReturnReason(e.target.value)} />
                  </label>
                  <button disabled={busy} onClick={returnToAdmin} className={`${primary} w-full`}>{t('Return to admin', 'إرجاع للأدمن')}</button>
                </>
              )}
              {fixed === true && (
                <>
                  <label className="block text-sm">
                    {t('Upload a photo you took of the repaired site', 'ارفعي صورة للموقع بعد الإصلاح')} <span className="text-red-500">*</span>
                    <span
                      onDragOver={(e) => e.preventDefault()}
                      onDrop={(e) => { e.preventDefault(); choosePhoto(e.dataTransfer.files[0]) }}
                      className="mt-1 flex cursor-pointer flex-col items-center gap-2 rounded-2xl border-2 border-dashed border-slate-200 p-8 text-center"
                    >
                      {workPhoto ? <img src={workPhoto} alt="" className="max-h-48 rounded-xl" /> : <Upload size={22} />}
                      <b>{workPhoto ? t('Replace photo', 'تغيير الصورة') : t('Choose a photo to upload', 'اختاري صورة للرفع')}</b>
                      <small className="text-slate-500">{t('Drag and drop or browse. Any image type, up to 50 MB', 'اسحبي الصورة أو اختاريها. أي نوع صورة، حتى 50 ميجا')}</small>
                    </span>
                    <input type="file" accept={PHOTO_TYPES} hidden onChange={(e) => { choosePhoto(e.target.files[0]); e.target.value = '' }} />
                  </label>
                  {workPhoto && (
                    <RepairComparison before={report.photoUrl} after={workPhoto} checking={!workCheck}
                      decision={workCheck?.aiDecision} repairScore={workCheck?.aiRepairScore}
                      hint={t('This is a suggestion. You can still submit, and the admin will see it too.', 'ده رأي مساعد. تقدر تبعت عادي، والأدمن هيشوفه كمان.')} />
                  )}
                  <label className="block text-sm">
                    {t('Work note', 'ملاحظة الشغل')} <span className="text-red-500">*</span>
                    <textarea className="input" rows={4} maxLength={2000} value={workNote} onChange={(e) => setWorkNote(e.target.value)} />
                  </label>
                  <button disabled={busy} onClick={submitWork} className={`${primary} w-full`}>{t('Submit for verification', 'إرسال للتحقق')}</button>
                </>
              )}
            </section>
          )}

          {reportManager && report.status === 'PENDING_VERIFICATION' && (
            <section className={`${card} space-y-4 border-teal-200`}>
              <h3 className="font-bold">{t('Verify the repair', 'تحقق من الإصلاح')}</h3>
              {repairComparison(t('This is a suggestion. The decision is yours.', 'ده رأي مساعد، والقرار ليك.'))}
              <p className="rounded-xl bg-slate-50 p-4 text-sm"><b>{t('Team note', 'ملاحظة الفريق')}:</b> {report.resolution?.note}</p>
              <button disabled={busy} onClick={() => run(`/admin/reports/${report.id}/verify-repair`, { approved: true, note: '' }, t('Citizen notified', 'تم إخطار المواطن'))} className={`${primary} w-full`}>
                {t('Accept and notify citizen', 'قبول وإخطار المواطن')}
              </button>
              <button disabled={busy} onClick={() => run(`/admin/reports/${report.id}/verify-repair`, { approved: false, note: '' }, t('Returned to team', 'تمت الإعادة للفريق'))} className={`${outline} w-full`}>
                {t('Return to team', 'إعادة للفريق')}
              </button>
            </section>
          )}

          {report.resolution && showsSubmittedRepair(role, report.status) && (
            <section className={`${card} space-y-4`}>
              <h3 className="font-bold">{t('Submitted repair', 'الإصلاح اللي اتبعت')}</h3>
              {repairComparison()}
              <p className="rounded-xl bg-slate-50 p-4 text-sm"><b>{t('Team note', 'ملاحظة الفريق')}:</b> {report.resolution.note}</p>
            </section>
          )}

          {role === 'CITIZEN' && report.status === 'AWAITING_CONFIRMATION' && (
            <section className={`${card} space-y-4 border-orange-300`}>
              <div>
                <h3 className="text-lg font-bold">{t('Is the problem fixed?', 'هل المشكلة اتصلحت؟')}</h3>
                <p className="text-sm text-slate-500">{t('Compare the photos and confirm the problem is fixed.', 'قارني الصور وأكدي إن المشكلة اتصلحت.')}</p>
              </div>
              {photos}
              <p className="text-sm"><b>{t('Team note', 'ملاحظة الفريق')}:</b> {report.resolution?.note}</p>
              <div className="flex flex-wrap gap-3">
                <button onClick={() => { setError(''); setDialog('confirm') }} className={primary}>{t('Confirm resolution', 'تأكيد الإصلاح')}</button>
                <button onClick={() => { setError(''); setDialog('unresolved') }} className={outline}>{t('Report unresolved', 'الإبلاغ عن عدم الحل')}</button>
              </div>
            </section>
          )}

          {canReview(role, report) && (
            <section className={`${card} space-y-4 border-teal-200`}>
              <h3 className="font-bold">{t('Review decision', 'قرار المراجعة')}</h3>
              {report.status === 'RETURNED_TO_ADMIN' && returned?.note && (
                <p className="rounded-xl bg-amber-50 p-4 text-sm text-amber-800">
                  <b>{t('Why it was returned', 'سبب الإرجاع')}:</b> {returned.note}
                  {returned.changedByName && <span className="mt-1 block text-xs">{returned.changedByName}</span>}
                </p>
              )}
              <div className="grid grid-cols-2 gap-3">
                <button onClick={() => setDecision('valid')} className={pick(decision === 'valid', 'border-emerald-600 bg-emerald-50 text-emerald-700')}>{t('Valid', 'صالح')}</button>
                <button onClick={() => setDecision('invalid')} className={pick(decision === 'invalid', 'border-red-600 bg-red-50 text-red-700')}>{t('Not valid', 'غير صالح')}</button>
              </div>
              {decision === 'valid' && (
                <>
                  <label className="block text-sm">
                    {t('Priority', 'الأولوية')}
                    <select className="input" value={priority || report.priority} onChange={(e) => setPriority(e.target.value)}>
                      {Object.entries(priorityLabels).map(([value, label]) => <option key={value} value={value}>{t(...label)}</option>)}
                    </select>
                  </label>
                  <label className="block text-sm">
                    {t('Team', 'الفريق')}
                    <select className="input" value={chosenTeam?.id ?? ''} onChange={(e) => setTeamId(e.target.value)}>
                      {!chosenTeam && <option value="">{t('Choose a team', 'اختار فريق')}</option>}
                      {teams.map((x) => (
                        <option key={x.id} value={x.id}>
                          {x.name} · {t(...issueLabels[x.issueType])} · {t(`${x.membersCount ?? 0} members`, `عدد الأفراد ${x.membersCount ?? 0}`)}
                        </option>
                      ))}
                    </select>
                    <span className="mt-1 block text-xs text-slate-500">
                      {t('Only the members of this team will get the report.', 'البلاغ هيوصل لأفراد الفريق ده بس.')}
                    </span>
                  </label>
                  {chosenTeam && !chosenTeam.membersCount && (
                    <p className="rounded-xl bg-amber-50 p-4 text-sm text-amber-800">
                      {t('This team has no members, so nobody will get the report. Add members to it first.', 'الفريق ده مفيهوش أفراد، فالبلاغ مش هيوصل لحد. ضيف له أفراد الأول.')}
                    </p>
                  )}
                  {chosenTeam && chosenTeam.issueType !== report.issueType && (
                    <p className="rounded-xl bg-amber-50 p-4 text-sm text-amber-800">
                      {t('This team handles a different type of problem.', 'الفريق ده متخصص في نوع مشاكل تاني.')}
                    </p>
                  )}
                </>
              )}
              <label className="block text-sm">
                {t('Note (optional)', 'ملاحظة (اختياري)')}
                <textarea className="input" rows={4} maxLength={255} value={note} onChange={(e) => setNote(e.target.value)} />
              </label>
              <button disabled={busy} onClick={submitReview} className={`${primary} w-full`}>
                {decision === 'valid' ? t('Assign to team', 'تعيين لفريق') : t('Reject report', 'رفض البلاغ')}
              </button>
            </section>
          )}

          <section className={`${card} space-y-4`}>
            <h3 className="font-bold">{role === 'MAINTENANCE' ? t('Task details', 'تفاصيل المهمة') : t('Summary', 'الملخص')}</h3>
            {report.photoUrl && <img src={report.photoUrl} alt="" className="max-h-72 rounded-xl" />}
            <p className="text-sm">{report.description || t('No description provided', 'مفيش وصف')}</p>
            <div className="flex items-center gap-3 rounded-xl bg-slate-50 p-4">
              <MapPin size={18} className="text-brand" />
              <div className="flex-1">
                <b className="text-sm">{report.streetOrLandmark}</b>
                <p className="text-xs text-slate-500">{report.lat?.toFixed(5)}, {report.lng?.toFixed(5)}</p>
              </div>
              <button onClick={copyAddress} className="flex cursor-pointer items-center gap-2 rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm font-semibold">
                <Copy size={14} /> {t('Copy address', 'نسخ العنوان')}
              </button>
            </div>
            {role === 'MAINTENANCE' && reviewNote && (
              <p className="rounded-xl bg-blue-50 p-4 text-sm text-blue-700"><b>{t('Admin note', 'ملاحظة الأدمن')}:</b> {reviewNote}</p>
            )}
            {role !== 'MAINTENANCE' && (
              <dl className="grid gap-4 sm:grid-cols-2">
                {details.map(([label, value]) => (
                  <div key={label}><dt className="text-xs text-slate-500">{label}</dt><dd className="font-semibold">{value || '—'}</dd></div>
                ))}
              </dl>
            )}
          </section>
        </div>

        <section className={`${card} h-fit`}>
          <h3 className="mb-4 font-bold">{t('Timeline', 'المسار')}</h3>
          <ol>
            {stages.map(([label, date], i) => (
              <li key={i} className="flex gap-3">
                <div className="flex flex-col items-center">
                  <span className={`flex size-6 items-center justify-center rounded-full border-2 text-xs ${i <= done ? 'border-brand bg-brand text-white' : 'border-slate-200'}`}>{i <= done && '✓'}</span>
                  {i < stages.length - 1 && <span className={`w-0.5 flex-1 ${i < done ? 'bg-brand' : 'bg-slate-200'}`} />}
                </div>
                <div className={`pb-5 text-sm ${i <= done ? '' : 'text-slate-400'}`}>
                  <b>{label}</b>
                  {i <= done && date && <p className="text-xs font-normal text-slate-500">{fmt(date)}</p>}
                  {i === 5 && i <= done && report.resolution?.note && <p className="text-xs italic text-slate-500">“{report.resolution.note}”</p>}
                </div>
              </li>
            ))}
          </ol>
        </section>
      </div>

      {dialog && (
        <Modal title={dialog === 'confirm' ? t('Confirm resolution', 'تأكيد الإصلاح') : t('Report unresolved', 'الإبلاغ عن عدم الحل')} onClose={() => setDialog(null)}>
          <div className="space-y-4">
            {dialog === 'confirm' && (
              <>
                <p className="text-sm text-slate-500">{t('How was the work of', 'إيه رأيك في شغل')} {report.teamName}؟</p>
                <div className="flex justify-center gap-1">
                  {[1, 2, 3, 4, 5].map((n) => (
                    <button key={n} type="button" onClick={() => setStars(n)} aria-label={`${n}`} className="cursor-pointer">
                      <Star size={32} className={n <= stars ? 'fill-amber-400 text-amber-400' : 'text-slate-300'} />
                    </button>
                  ))}
                </div>
              </>
            )}
            <label className="block text-sm">
              {t('Comment (optional)', 'تعليق (اختياري)')}
              <textarea className="input" rows={4} maxLength={500} value={comment} onChange={(e) => setComment(e.target.value)} />
            </label>
            {error && <p role="alert" className="form-error">{error}</p>}
            <div className="flex justify-end gap-3">
              <button onClick={() => setDialog(null)} className={outline}>{t('Cancel', 'إلغاء')}</button>
              <button
                disabled={busy || (dialog === 'confirm' && stars === 0)}
                onClick={() => run(`/reports/${report.id}/confirmation`, { confirmed: dialog === 'confirm', stars: dialog === 'confirm' ? stars : undefined, comment }, t('Thank you', 'شكراً'))}
                className={primary}
              >
                {t('Submit', 'إرسال')}
              </button>
            </div>
          </div>
        </Modal>
      )}

      {toast && (
        <div role="status" className="fixed bottom-6 end-6 z-[3000] rounded-xl bg-navy px-5 py-3 text-sm font-semibold text-white shadow-xl">✓ {toast}</div>
      )}
    </div>
  )
}

/** While a repair waits for verification, the admin sees it in the verification section instead. */
function showsSubmittedRepair(role, status) {
  return role !== 'CITIZEN' && (['AWAITING_CONFIRMATION', 'RESOLVED'].includes(status)
    || (role === 'MAINTENANCE' && status === 'PENDING_VERIFICATION'))
}

function toFile(dataUrl) {
  const [metadata, encoded] = dataUrl.split(',')
  const type = metadata.match(/data:(.*?);base64/)?.[1] || 'image/jpeg'
  const bytes = Uint8Array.from(atob(encoded), (character) => character.charCodeAt(0))
  return new File([bytes], 'repair-photo.jpg', { type })
}

function canReview(role, report) {
  return ['ADMIN', 'WORKER'].includes(role) && ['UNDER_REVIEW', 'RETURNED_TO_ADMIN'].includes(report.status)
}
