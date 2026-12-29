const bases = { CITIZEN: '/citizen/reports', MAINTENANCE: '/maintenance/tasks', ADMIN: '/admin/reports', WORKER: '/worker/reports' }

export function reportLink(notification, role) {
  const code = notification.reportCode || notification.message.match(/UA-\d+/)?.[0]
  return code ? `${bases[role]}/${code}` : null
}
