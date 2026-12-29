import { ChevronLeft, ChevronRight } from 'lucide-react'
import { useLanguage } from '../context/Language'

/** The first and last page, and the pages around the current one. */
function visiblePages(page, pageCount) {
  const pages = []
  for (let n = 1; n <= pageCount; n += 1) {
    if (n === 1 || n === pageCount || Math.abs(n - page) <= 1) pages.push(n)
    else if (pages.at(-1) !== '…') pages.push('…')
  }
  return pages
}

export default function Pagination({ page, pageCount, from, to, total, onChange }) {
  const { t } = useLanguage()
  if (pageCount === 1) return null

  const button = 'flex size-10 cursor-pointer items-center justify-center rounded-xl border text-sm font-semibold disabled:cursor-not-allowed disabled:opacity-40'
  const plain = 'border-slate-200 bg-white hover:bg-slate-50'

  return (
    <nav aria-label={t('Pages', 'الصفحات')} className="flex flex-wrap items-center justify-between gap-3">
      <p className="text-sm text-slate-500">{t(`${from} to ${to} of ${total}`, `من ${from} لـ ${to}، والإجمالي ${total}`)}</p>
      <div className="flex flex-wrap items-center gap-1.5">
        <button type="button" className={`${button} ${plain}`} disabled={page === 1} onClick={() => onChange(page - 1)}
          aria-label={t('Previous page', 'الصفحة السابقة')}>
          <ChevronLeft size={18} className="rtl:rotate-180" />
        </button>
        {visiblePages(page, pageCount).map((n, i) => (n === '…'
          ? <span key={`gap-${i}`} className="px-1 text-slate-500">…</span>
          : (
            <button type="button" key={n} aria-current={n === page ? 'page' : undefined} onClick={() => onChange(n)}
              className={`${button} ${n === page ? 'border-brand bg-brand text-white' : plain}`}>
              {n}
            </button>
          )))}
        <button type="button" className={`${button} ${plain}`} disabled={page === pageCount} onClick={() => onChange(page + 1)}
          aria-label={t('Next page', 'الصفحة التالية')}>
          <ChevronRight size={18} className="rtl:rotate-180" />
        </button>
      </div>
    </nav>
  )
}
