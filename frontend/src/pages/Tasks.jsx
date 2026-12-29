import { useEffect, useState } from 'react'
import { Inbox } from 'lucide-react'
import { api } from '../api/client'
import ReportCard from '../components/ReportCard'
import Pagination from '../components/Pagination'
import { useLanguage } from '../context/Language'
import { usePages } from '../usePages'

export default function Tasks() {
  const { t } = useLanguage()
  const [tasks, setTasks] = useState([])
  const [active, setActive] = useState(0)
  const [error, setError] = useState('')

  useEffect(() => {
    let active = true
    function loadTasks() {
      api('/maintenance/tasks')
        .then((latest) => { if (active) { setTasks(latest); setError('') } })
        .catch((e) => { if (active) setError(e.message) })
    }
    loadTasks()
    // The whole team shares the tasks, so what a teammate finishes shows up here by itself.
    const timer = window.setInterval(loadTasks, 10000)
    return () => { active = false; window.clearInterval(timer) }
  }, [])

  const tabs = [
    [t('New', 'جديدة'), ['ASSIGNED']],
    [t('In progress', 'قيد التنفيذ'), ['IN_PROGRESS']],
    [t('Awaiting verification', 'في انتظار المراجعة'), ['PENDING_VERIFICATION', 'AWAITING_CONFIRMATION']],
    [t('Completed', 'مكتملة'), ['RESOLVED']],
  ]
  const filter = (index) => tasks.filter((task) => tabs[index][1].includes(task.status))

  const { shown, pager } = usePages(filter(active), String(active))

  if (error) return <p role="alert" className="form-error">{error}</p>

  return (
    <div className="space-y-5">
      <h1 className="text-2xl font-extrabold">{t('My tasks', 'مهامي')}</h1>

      <div className="flex w-fit flex-wrap gap-1 rounded-xl border border-slate-200 bg-white p-1 text-sm font-semibold">
        {tabs.map(([label], index) => (
          <button key={label} onClick={() => setActive(index)}
            className={`cursor-pointer rounded-lg px-4 py-2 ${active === index ? 'bg-brand text-white' : 'text-slate-500'}`}>
            {label} <span className="ms-1 rounded-full bg-slate-400/20 px-2 text-xs">{filter(index).length}</span>
          </button>
        ))}
      </div>

      {filter(active).length === 0 && (
        <div className="flex flex-col items-center gap-3 rounded-2xl border border-slate-200 bg-white p-16">
          <span className="rounded-xl bg-teal-50 p-3 text-brand"><Inbox /></span>
          <p className="font-semibold">{t('No tasks here', 'مفيش مهام هنا')}</p>
        </div>
      )}

      {shown.map((task) => <ReportCard key={task.id} report={task} to={task.code} />)}
      <Pagination {...pager} />
    </div>
  )
}