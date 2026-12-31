import { useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { Search, UserMinus, UserPlus } from 'lucide-react'
import { api, apiAll } from '../api/client'
import Modal from '../components/Modal'
import Pagination from '../components/Pagination'
import { useLanguage } from '../context/Language'
import { issueLabels, teamTypeLabels } from '../labels'
import { usePages } from '../usePages'

export default function AdminTeamDetails() {
  const { id } = useParams()
  const teamId = Number(id)
  const { t } = useLanguage()
  const [team, setTeam] = useState()
  const [staff, setStaff] = useState([])
  const [error, setError] = useState('')
  const [adding, setAdding] = useState(false)
  const [removing, setRemoving] = useState(null)
  const [search, setSearch] = useState('')
  const [chosen, setChosen] = useState([])
  const [saving, setSaving] = useState(false)
  const [saveError, setSaveError] = useState('')

  const load = () => Promise.all([api(`/admin/teams/${teamId}`), apiAll('/admin/staff')])
    .then(([teamData, everyone]) => {
      setTeam(teamData)
      setStaff(everyone.filter((u) => u.role === teamData.memberRole))
      setError('')
    })
    .catch((e) => setError(e.message))
  // eslint-disable-next-line react-hooks/exhaustive-deps
  useEffect(() => { load() }, [teamId])

  const members = staff.filter((u) => u.team?.id === teamId)
  const { shown, pager } = usePages(members, id)

  if (error) return <p role="alert" className="form-error">{error}</p>
  if (!team) return <p>{t('Loading…', 'جاري التحميل…')}</p>

  const forWorkers = team.memberRole === 'WORKER'
  const others = staff.filter((u) => u.active && u.team?.id !== teamId)
  // People without a team come first.
  const matches = others
    .filter((u) => `${u.fullName} ${u.username} ${u.mobile}`.toLowerCase().includes(search.toLowerCase()))
    .sort((a, b) => Boolean(a.team) - Boolean(b.team))

  function openAdding() {
    setSearch('')
    setChosen([])
    setSaveError('')
    setAdding(true)
  }

  function openRemoving(user) {
    setSaveError('')
    setRemoving(user)
  }

  const toggle = (userId) =>
    setChosen((old) => (old.includes(userId) ? old.filter((x) => x !== userId) : [...old, userId]))

  async function addChosen(e) {
    e.preventDefault()
    setSaving(true)
    setSaveError('')
    try {
      for (const userId of chosen) {
        await api(`/admin/teams/${teamId}/members/${userId}`, { method: 'PUT' })
        setChosen((old) => old.filter((x) => x !== userId))
      }
      setAdding(false)
    } catch (err) {
      setSaveError(err.message)
    }
    await load()
    setSaving(false)
  }

  async function remove() {
    setSaving(true)
    setSaveError('')
    try {
      await api(`/admin/teams/${teamId}/members/${removing.id}`, { method: 'DELETE' })
      setRemoving(null)
      await load()
    } catch (err) {
      setSaveError(err.message)
    }
    setSaving(false)
  }

  const cancelStyle = 'cursor-pointer rounded-xl border border-slate-200 px-5 py-3 text-sm font-semibold disabled:opacity-50'

  return (
    <div className="space-y-5">
      <nav className="text-sm text-slate-500"><Link to="/admin/teams">{t('Teams', 'الفرق')}</Link> / {team.name}</nav>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold">{team.name}</h1>
          <p className="text-slate-500">{t(...teamTypeLabels[team.memberRole])} · {t(...issueLabels[team.issueType])}</p>
        </div>
        <button onClick={openAdding} className="flex cursor-pointer items-center gap-2 rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white">
          <UserPlus size={18} /> {t('Add members', 'إضافة أعضاء')}
        </button>
      </div>

      <section className="overflow-x-auto rounded-2xl border border-slate-200 bg-white">
        <h2 className="p-5 font-bold">{t('Team members', 'أعضاء الفريق')} ({members.length})</h2>
        {members.length === 0 ? (
          <p className="p-10 text-center text-slate-500">{t('No members in this team yet.', 'مفيش أعضاء في الفريق لسه.')}</p>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-slate-50 text-xs text-slate-500">
              <tr>{[t('Name', 'الاسم'), t('Username', 'اسم المستخدم'), t('Mobile', 'الموبايل'), ''].map((h, i) => <th key={i} className="p-4 text-start">{h}</th>)}</tr>
            </thead>
            <tbody>
              {shown.map((u) => (
                <tr key={u.id} className="border-t border-slate-100">
                  <td className="p-4 font-semibold">
                    {u.fullName}
                    {!u.active && <span className="ms-2 text-xs font-normal text-red-600">{t('Inactive', 'متوقف')}</span>}
                  </td>
                  <td className="p-4 text-slate-500">{u.username}</td>
                  <td className="p-4">{u.mobile}</td>
                  <td className="p-4 text-end">
                    <button onClick={() => openRemoving(u)} title={t('Remove from team', 'إخراج من الفريق')} aria-label={t('Remove from team', 'إخراج من الفريق')}
                      className="cursor-pointer p-1.5 text-red-600 hover:text-red-800">
                      <UserMinus size={18} />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </section>
      <Pagination {...pager} />

      {adding && (
        <Modal title={t('Add members', 'إضافة أعضاء')} onClose={() => !saving && setAdding(false)}>
          {others.length === 0 ? (
            <div className="space-y-4 text-sm">
              <p className="text-slate-500">{forWorkers
                ? t('There are no other workers to add.', 'مفيش عمال (Worker) تانيين تضيفهم.')
                : t('There is no other maintenance staff to add.', 'مفيش عمال صيانة تانيين تضيفهم.')}</p>
              <Link to={forWorkers ? '/admin/workers' : '/admin/maintenance'} className="font-semibold text-brand">{forWorkers
                ? t('Add workers first', 'ضيف عمال (Worker) الأول')
                : t('Add maintenance staff first', 'ضيف عمال صيانة الأول')}</Link>
            </div>
          ) : (
            <form onSubmit={addChosen} className="space-y-4">
              <div className="relative">
                <Search size={18} className="absolute start-4 top-4 text-slate-400" />
                <input className="input input-with-leading-icon" value={search} onChange={(e) => setSearch(e.target.value)}
                  placeholder={forWorkers ? t('Search workers', 'ابحث عن الـ Worker') : t('Search maintenance staff', 'ابحث عن عمال الصيانة')} />
              </div>
              <ul className="max-h-72 divide-y divide-slate-100 overflow-y-auto rounded-xl border border-slate-200">
                {matches.map((u) => (
                  <li key={u.id}>
                    <label className="flex cursor-pointer items-center gap-3 p-3 text-sm">
                      <input type="checkbox" checked={chosen.includes(u.id)} onChange={() => toggle(u.id)} className="size-4 accent-brand" />
                      <span>
                        <b>{u.fullName}</b>
                        <span className="block text-xs text-slate-500">
                          {u.team
                            ? t(`Now in ${u.team.name}, will move here`, `دلوقتي في ${u.team.name}، وهيتنقل هنا`)
                            : t('No team', 'من غير فريق')}
                        </span>
                      </span>
                    </label>
                  </li>
                ))}
                {matches.length === 0 && <li className="p-4 text-center text-sm text-slate-500">{t('No results', 'مفيش نتايج')}</li>}
              </ul>
              {saveError && <p role="alert" className="form-error">{saveError}</p>}
              <div className="flex justify-end gap-3">
                <button type="button" disabled={saving} onClick={() => setAdding(false)} className={cancelStyle}>{t('Cancel', 'إلغاء')}</button>
                <button disabled={saving || chosen.length === 0} className="cursor-pointer rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white disabled:opacity-50">
                  {t('Add', 'إضافة')} {chosen.length > 0 && `(${chosen.length})`}
                </button>
              </div>
            </form>
          )}
        </Modal>
      )}

      {removing && (
        <Modal title={t('Remove from team', 'إخراج من الفريق')} onClose={() => !saving && setRemoving(null)}>
          <div className="space-y-5">
            <div>
              <p className="font-semibold">{removing.fullName}</p>
              <p className="mt-2 text-sm text-slate-500">
                {t('The account stays, and you can add it to any team later.', 'الحساب هيفضل موجود، وتقدر تضيفه لأي فريق بعد كده.')}
              </p>
            </div>
            {saveError && <p role="alert" className="form-error">{saveError}</p>}
            <div className="flex justify-end gap-3">
              <button type="button" disabled={saving} onClick={() => setRemoving(null)} className={cancelStyle}>{t('Cancel', 'إلغاء')}</button>
              <button type="button" disabled={saving} onClick={remove}
                className="cursor-pointer rounded-xl bg-red-700 px-5 py-3 text-sm font-semibold text-white hover:bg-red-800 disabled:opacity-50">{t('Remove', 'إخراج')}</button>
            </div>
          </div>
        </Modal>
      )}
    </div>
  )
}
