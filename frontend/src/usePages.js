import { useState } from 'react'

const PAGE_SIZE = 20

/** Splits a list into pages. A new filter goes back to the first page. */
export function usePages(items, filter = '') {
  const [chosen, setChosen] = useState({ filter, page: 1 })
  const pageCount = Math.max(1, Math.ceil(items.length / PAGE_SIZE))
  const page = chosen.filter === filter ? Math.min(chosen.page, pageCount) : 1
  const start = (page - 1) * PAGE_SIZE

  return {
    shown: items.slice(start, start + PAGE_SIZE),
    pager: {
      page,
      pageCount,
      from: start + 1,
      to: Math.min(start + PAGE_SIZE, items.length),
      total: items.length,
      onChange: (next) => {
        setChosen({ filter, page: next })
        window.scrollTo({ top: 0 })
      },
    },
  }
}
