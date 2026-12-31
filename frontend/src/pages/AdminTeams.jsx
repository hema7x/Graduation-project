import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { Plus, Star, UserPlus } from 'lucide-react'
import { api, getSession } from '../api/client'
import { Input } from '../components/Fields'
import Modal from '../components/Modal'
import Pagination from '../components/Pagination'
import { useLanguage } from '../context/Language'
import { issueLabels, teamTypeLabels } from '../labels'
import { usePages } from '../usePages'

const icons = { ROAD_DAMAGE: '🚧', GARBAGE_ACCUMULATION: '🗑️', WATER_LEAKAGE: '💧' }

export default function AdminTeams() {
  const { t } = useLanguage()
  const governorate = getSession().user.governorate
  const [teams, setTeams] = useState([])
  const { shown, pager } = usePages(teams)
  const [adding, setAdding] = useState(false)
  const [error, setError] = useState('')

  const load = () => api('/admin/teams').then(setTeams).catch(() => {})
  useEffect(() => { load() }, [])

  async function add(e) {
    e.preventDefault()
    const { name, memberRole, issueType } = Object.fromEntries(new FormData(e.target))
    if (teams.some((x) => x.name.toLowerCase() === name.trim().toLowerCase())) {
      return setError(t('A team with this name already exists', 'فريق بنفس الاسم موجود'))
    }
    try {
      await api('/admin/teams', { method: 'POST', body: { name: name.trim(), memberRole, issueType } })
      setAdding(false)
      setError('')
      load()
    } catch (err) {
      setError(err.message)
    }
  }

  return (
    <div className="space-y-5">
      <div className="flex items-center justify-between">
        <h1 className="text-2xl font-extrabold">{t('Teams', 'الفرق')}</h1>
        <button onClick={() => setAdding(true)} className="flex cursor-pointer items-center gap-2 rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white">
          <Plus size={18} /> {t('Add team', 'إضافة فريق')}
        </button>
      </div>

      <div className="grid gap-5 md:grid-cols-2 xl:grid-cols-3">
        {shown.map((team) => (
          <article key={team.id} className="space-y-4 rounded-2xl border border-slate-200 bg-white p-6">
            <div className="flex items-center gap-3">
              <span className="flex size-12 items-center justify-center rounded-xl bg-teal-50 text-xl">{icons[team.issueType]}</span>
              <div>
                <h3 className="font-bold">{team.name}</h3>
                <p className="text-xs font-semibold text-brand">{t(...teamTypeLabels[team.memberRole])}</p>
                <p className="text-xs text-slate-500">{t(...issueLabels[team.issueType])}</p>
              </div>
            </div>
            <p className="flex items-center gap-1 text-sm">
              <Star size={16} className="fill-amber-400 text-amber-400" />
              {team.averageRating == null ? '—' : <b>{team.averageRating.toFixed(1)}</b>}
              <span className="text-xs text-slate-500">({team.ratingsCount})</span>
            </p>
            <div className="grid grid-cols-2 gap-3 text-center">
              <div className="rounded-xl bg-slate-50 p-3"><b className="text-xl">{team.membersCount}</b><p className="text-xs text-slate-500">{t('Members', 'الأعضاء')}</p></div>
              <div className="rounded-xl bg-slate-50 p-3"><b className="text-xl">{team.activeTasks}</b><p className="text-xs text-slate-500">{t('Active tasks', 'مهام نشطة')}</p></div>
            </div>
            <Link to={`/admin/teams/${team.id}`} className="flex items-center justify-center gap-2 rounded-xl border border-slate-200 px-5 py-3 text-sm font-semibold">
              <UserPlus size={18} /> {t('View and add members', 'عرض وإضافة أعضاء')}
            </Link>
          </article>
        ))}
      </div>
      <Pagination {...pager} />

      {adding && (
        <Modal title={t('Add team', 'إضافة فريق')} onClose={() => setAdding(false)}>
          <form onSubmit={add} className="space-y-4">
            <Input label={t('Team name', 'اسم الفريق')} name="name" required />
            <label className="block text-sm">
              {t('Team type', 'نوع الفريق')}
              <select name="memberRole" className="input">
                {Object.entries(teamTypeLabels).map(([value, label]) => <option key={value} value={value}>{t(...label)}</option>)}
              </select>
            </label>
            <label className="block text-sm">
              {t('Category', 'نوع المشكلة')}
              <select name="issueType" className="input">
                {Object.entries(issueLabels).map(([value, label]) => <option key={value} value={value}>{t(...label)}</option>)}
              </select>
            </label>
            <p className="text-sm text-slate-500">{t('Governorate', 'المحافظة')}: <b>{t(governorate.nameEn, governorate.nameAr)}</b></p>
            {error && <p role="alert" className="form-error">{error}</p>}
            <div className="flex justify-end gap-3">
              <button type="button" onClick={() => setAdding(false)} className="cursor-pointer rounded-xl border border-slate-200 px-5 py-3 text-sm font-semibold">{t('Cancel', 'إلغاء')}</button>
              <button className="cursor-pointer rounded-xl bg-brand px-5 py-3 text-sm font-semibold text-white">{t('Add', 'إضافة')}</button>
            </div>
          </form>
        </Modal>
      )}
    </div>
  )
}
