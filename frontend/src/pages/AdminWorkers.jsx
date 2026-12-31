import { useEffect, useState } from 'react'
import { Plus, Search, Trash2 } from 'lucide-react'
import { api, apiAll, getSession } from '../api/client'
import { Input } from '../components/Fields'
import Modal from '../components/Modal'
import Pagination from '../components/Pagination'
import { useLanguage } from '../context/Language'
import { usePages } from '../usePages'

/** The staff of one role at a time, starting with the workers, or only the maintenance staff. */
export default function AdminWorkers({ maintenance = false }) {
  const { t } = useLanguage()
  const me = getSession().user
  const [staff, setStaff] = useState([])
  const [teams, setTeams] = useState([])
  const [search, setSearch] = useState('')
  const [tab, setTab] = useState(maintenance ? 'MAINTENANCE' : 'WORKER')
  const [adding, setAdding] = useState(false)
  const [role, setRole] = useState('MAINTENANCE')
  const [error, setError] = useState('')
  const [pendingStatusChange, setPendingStatusChange] = useState(null)
  const [statusError, setStatusError] = useState('')
  const [savingStatus, setSavingStatus] = useState(false)

  const load = () => apiAll('/admin/staff').then(setStaff).catch(() => {})
  useEffect(() => {
    load()
    api('/admin/teams').then(setTeams).catch(() => {})
  }, [])

  const text = search.toLowerCase()
  const visible = staff
    .filter((u) => u.role === tab)
    .filter((u) => `${u.fullName} ${u.username} ${u.mobile}`.toLowerCase().includes(text))
  const { shown, pager } = usePages(visible, `${tab}|${text}`)
  const roleLabel = (u) => {
    if (u.role === 'ADMIN') return t('Admin', 'مسؤول')
    if (u.role === 'WORKER') return [t('Worker', 'عامل'), u.teamName].filter(Boolean).join(' · ')
    return `${t('Maintenance', 'الصيانة')} · ${u.teamName ?? t('No team', 'من غير فريق')}`
  }
  const addTitle = maintenance ? t('Add maintenance staff', 'إضافة عامل صيانة') : t('Add worker', 'إضافة عامل')
  const searchPlaceholder = {
    ADMIN: t('Search admins', 'ابحث عن الأدمن'),
    WORKER: t('Search workers', 'ابحث عن الـ Worker'),
    MAINTENANCE: t('Search maintenance staff', 'ابحث عن عمال الصيانة'),
  }[tab]

  async function add(e) {
    e.preventDefault()
    const data = Object.fromEntries(new FormData(e.target))
    try {
      await api('/admin/staff', { method: 'POST', body: { ...data, teamId: data.teamId ? Number(data.teamId) : undefined } })
      setAdding(false)
      setError('')
      // Show the role that was just added, otherwise the new account would not be in the list.
      setTab(data.role)
      load()
    } catch (err) {
      setError(err.message)
    }
  }

  function toggleActive(user) {
    setStatusError('')
    setPendingStatusChange(user)
  }

  async function confirmStatusChange() {
    if (!pendingStatusChange) return
    const action = pendingStatusChange.active ? 'deactivate' : 'activate'
    setSavingStatus(true)
    setStatusError('')
    try {
      await api(`/admin/staff/${pendingStatusChange.id}/${action}`, { method: 'PATCH' })
      setPendingStatusChange(null)
      await load()
    } catch (err) {
      setStatusError(err.message)
    } finally {
      setSavingStatus(false)
    }
  }

  const tabs = [
    ['ADMIN', t('Admin', 'مسؤول')],
    ['WORKER', t('Worker', 'عامل')],
    ['MAINTENANCE', t('Maintenance', 'الصيانة')],
  ]

  return (
    <div className="space-y-5">
      <div className="flex items-center justify-between">
        <h1 className="text-2xl font-extrabold">{maintenance ? t('Maintenance', 'الصيانة') : t('Workers', 'العاملون')}</h1>
        <button onClick={() => setAdding(true)} className="flex cursor-pointer items-center gap-2 rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white">
          <Plus size={18} /> {addTitle}
        </button>
      </div>

      <div className="flex flex-wrap gap-3">
        <div className="relative min-w-60 flex-1">
          <Search size={18} className="absolute start-4 top-4 text-slate-400" />
          <input className="input input-with-leading-icon" value={search} onChange={(e) => setSearch(e.target.value)} placeholder={searchPlaceholder} />
        </div>
        {!maintenance && (
          <div className="flex gap-1 rounded-xl border border-slate-200 bg-white p-1 text-sm font-semibold">
            {tabs.map(([id, label]) => (
              <button key={id} onClick={() => setTab(id)} className={`cursor-pointer rounded-lg px-4 py-2 ${tab === id ? 'bg-brand text-white' : ''}`}>
                {label}
              </button>
            ))}
          </div>
        )}
      </div>

      <div className="overflow-x-auto rounded-2xl border border-slate-200 bg-white">
        <table className="w-full text-sm">
          <thead className="bg-slate-50 text-xs text-slate-500">
            <tr>{[t('Name', 'الاسم'), t('Username', 'اسم المستخدم'), t('Role', 'الدور'), t('Governorate', 'المحافظة'), t('Mobile', 'الموبايل'), ''].map((h, i) => <th key={i} className="p-4 text-start">{h}</th>)}</tr>
          </thead>
          <tbody>
            {shown.length === 0 && (
              <tr><td colSpan={6} className="p-8 text-center text-slate-500">{t('No staff to show', 'مفيش عاملين هنا')}</td></tr>
            )}
            {shown.map((u) => (
              <tr key={u.username} className="border-t border-slate-100">
                <td className="p-4 font-semibold">{u.fullName}</td>
                <td className="p-4 text-slate-500">{u.username}</td>
                <td className="p-4"><span className="rounded-full bg-teal-50 px-3 py-1 text-xs font-semibold">{roleLabel(u)}</span></td>
                <td className="p-4">{t(u.governorate.nameEn, u.governorate.nameAr)}</td>
                <td className="p-4">{u.mobile}</td>
                <td className="p-4">
                  <button onClick={() => toggleActive(u)} disabled={u.username === me.username}
                    aria-label={u.active ? t('Deactivate', 'تعطيل') : t('Activate', 'تفعيل')}
                    title={u.active ? t('Deactivate account', 'تعطيل الحساب') : t('Activate account', 'تفعيل الحساب')}
                    className={`cursor-pointer p-1.5 disabled:cursor-not-allowed disabled:opacity-40 ${u.active ? 'text-red-600 hover:text-red-800' : 'text-emerald-600 hover:text-emerald-800'}`}>
                    <Trash2 size={16} />
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <Pagination {...pager} />

      {adding && (
        <Modal title={addTitle} onClose={() => setAdding(false)}>
          <form onSubmit={add} className="space-y-3">
            <Input label={t('Full name', 'الاسم')} name="fullName" required />
            <Input label={t('Username', 'اسم المستخدم')} name="username" pattern="[A-Za-z0-9._]{3,50}" required />
            <Input label={t('Email', 'الإيميل')} name="email" type="email" required />
            <Input label={t('Mobile', 'الموبايل')} name="mobile" pattern="01[0-9]{9}" required />
            <Input label={t('Password', 'كلمة السر')} name="password" type="password" minLength={8} required />
            {maintenance ? <input type="hidden" name="role" value="MAINTENANCE" /> : (
              <label className="block text-sm">
                {t('Role', 'الدور')}
                <select name="role" className="input" value={role} onChange={(e) => setRole(e.target.value)}>
                  <option value="MAINTENANCE">{t('Maintenance', 'الصيانة')}</option>
                  <option value="WORKER">{t('Worker', 'عامل')}</option>
                  <option value="ADMIN">{t('Admin', 'مسؤول')}</option>
                </select>
              </label>
            )}
            {role !== 'ADMIN' && (
              <label className="block text-sm">
                {t('Team', 'الفريق')}
                <select key={role} name="teamId" className="input">
                  <option value="">{t('No team for now', 'من غير فريق دلوقتي')}</option>
                  {teams.filter((x) => x.memberRole === role).map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                </select>
              </label>
            )}
            {error && <p role="alert" className="form-error">{error}</p>}
            <div className="flex justify-end gap-3">
              <button type="button" onClick={() => setAdding(false)} className="cursor-pointer rounded-xl border border-slate-200 px-5 py-3 text-sm font-semibold">{t('Cancel', 'إلغاء')}</button>
              <button className="cursor-pointer rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white">{t('Add', 'إضافة')}</button>
            </div>
          </form>
        </Modal>
      )}

      {pendingStatusChange && (
        <Modal
          title={pendingStatusChange.active ? t('Deactivate account', 'تعطيل الحساب') : t('Activate account', 'تفعيل الحساب')}
          onClose={() => !savingStatus && setPendingStatusChange(null)}
        >
          <div className="space-y-5">
            <div>
              <p className="font-semibold">{pendingStatusChange.fullName}</p>
              <p className="mt-2 text-sm text-slate-500">
                {pendingStatusChange.active
                  ? t('This account will no longer be able to sign in. You can activate it again later.', 'الحساب مش هيقدر يسجل دخول بعد التعطيل، وتقدر تفعّله تاني في أي وقت.')
                  : t('This account will be able to sign in and use the site again.', 'الحساب هيقدر يسجل دخول ويستخدم الموقع تاني.')}
              </p>
            </div>
            {statusError && <p role="alert" className="form-error">{statusError}</p>}
            <div className="flex justify-end gap-3">
              <button type="button" disabled={savingStatus} onClick={() => setPendingStatusChange(null)}
                className="cursor-pointer rounded-xl border border-slate-200 px-5 py-3 text-sm font-semibold disabled:opacity-50">
                {t('Cancel', 'إلغاء')}
              </button>
              <button type="button" disabled={savingStatus} onClick={confirmStatusChange}
                className={`cursor-pointer rounded-xl px-5 py-3 text-sm font-semibold text-white disabled:opacity-50 ${pendingStatusChange.active ? 'bg-red-700 hover:bg-red-800' : 'bg-brand hover:opacity-90'}`}>
                {savingStatus
                  ? t('Please wait…', 'جاري التنفيذ…')
                  : pendingStatusChange.active ? t('Deactivate', 'تعطيل') : t('Activate', 'تفعيل')}
              </button>
            </div>
          </div>
        </Modal>
      )}

    </div>
  )
}
