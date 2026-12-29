import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { Eye, Search } from 'lucide-react'
import { apiAll } from '../api/client'
import Pagination from '../components/Pagination'
import { useLanguage } from '../context/Language'
import { usePages } from '../usePages'

export default function AdminCitizens() {
  const { t } = useLanguage()
  const [citizens, setCitizens] = useState([])
  const [search, setSearch] = useState('')
  const [error, setError] = useState('')

  useEffect(() => {
    apiAll('/admin/citizens').then(setCitizens).catch((err) => setError(err.message))
  }, [])

  const text = search.toLowerCase()
  const visible = citizens.filter((c) => `${c.fullName} ${c.username} ${c.mobile} ${c.email}`.toLowerCase().includes(text))
  const { shown, pager } = usePages(visible, text)
  const headers = [t('Citizen', 'المواطن'), t('Email and mobile', 'الإيميل والموبايل'), t('Home governorate', 'محافظة السكن'), t('National ID', 'الرقم القومي'), t('Reports here', 'بلاغاته في محافظتك'), t('Joined', 'الانضمام'), '']

  return (
    <div className="space-y-5">
      <h1 className="text-2xl font-extrabold">{t('Citizens', 'المواطنون')}</h1>
      <span className="inline-block rounded-full bg-teal-50 px-3 py-1 text-xs font-semibold text-brand">{t('Total', 'الإجمالي')}: {citizens.length}</span>
      <div className="relative">
        <Search size={18} className="absolute start-4 top-4 text-slate-400" />
        <input className="input input-with-leading-icon" value={search} onChange={(e) => setSearch(e.target.value)}
          placeholder={t('Search by name, username, mobile or email', 'ابحث بالاسم أو اسم المستخدم أو الموبايل أو الإيميل')} />
      </div>
      {error && <p role="alert" className="text-sm text-red-600">{error}</p>}
      <div className="overflow-x-auto rounded-2xl border border-slate-200 bg-white">
        <table className="w-full text-sm">
          <thead className="bg-slate-50 text-xs text-slate-500">
            <tr>{headers.map((h, i) => <th key={i} className="p-4 text-start">{h}</th>)}</tr>
          </thead>
          <tbody>
            {visible.length === 0 && <tr><td colSpan={7} className="p-12 text-center">{t('No citizens found', 'مفيش مواطنين')}</td></tr>}
            {shown.map((c) => (
              <tr key={c.username} className="border-t border-slate-100">
                <td className="p-4"><b>{c.fullName}</b><p className="text-xs text-slate-500">{c.username}</p></td>
                <td className="p-4">{c.email}<p className="text-xs text-slate-500">{c.mobile}</p></td>
                <td className="p-4">{t(c.governorate.nameEn, c.governorate.nameAr)}</td>
                <td className="p-4">{c.nationalIdMasked}</td>
                <td className="p-4 font-semibold">{c.totalReports}</td>
                <td className="p-4">{c.joinedAt ? new Date(c.joinedAt).toLocaleDateString() : '—'}</td>
                <td className="p-4">
                  <Link to={c.username} className="flex items-center gap-2 rounded-xl border border-slate-200 px-3 py-2 font-semibold">
                    <Eye size={16} /> {t('View', 'عرض')}
                  </Link>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <Pagination {...pager} />
    </div>
  )
}
