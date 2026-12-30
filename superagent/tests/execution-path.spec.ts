/** A ticket works in the directory its request names when that directory exists, instead of a generated one. */
import { afterEach, describe, expect, it } from 'vitest'
import { mkdirSync, mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import type { Ticket } from '../src/core/index.ts'
import { ticketExecution } from '../src/executor/dsh.ts'
import { SettingsSchema } from '../src/policy.ts'
import { feishu, startRuntime, type Host } from './fixtures/host.ts'

let running: Host | undefined
afterEach(async () => { await running?.stop(); running = undefined })

const settings = SettingsSchema.parse({ executor: { directory: '/root' } })
const ticket = { id: 'ticket-0123456789abcdef', origin: { triggerId: 'tr1', triggerIds: [] },
  mandate: { strength: 'explicit', policyVersion: 'v1', basis: { rules: [] }, actor: { source: 'feishu', id: 'ou_a' }, scope: '' } } as unknown as Ticket
const accept = (extra: Record<string, unknown> = {}) => ({ kind: 'accept', title: 'Introduce the health project', scope: 'read it', reason: 'r',
  name: 'intro-health-project', ...extra }) as never
const workspace = mkdtempSync(join(tmpdir(), 'sa-workspace-'))

describe('ticketExecution workspace directory', () => {
  it('joins the execution root and the generated name when the request names no directory', () => {
    expect(ticketExecution(ticket, accept(), settings, '/state').directory)
      .toBe(join('/root', 'intro-health-project-ticket-01234'))
  })

  it('works in the existing directory the request names, keeping its name for reference', () => {
    const execution = ticketExecution(ticket, accept({ path: workspace }), settings, '/state')
    expect(execution.directory).toBe(workspace)
    expect(execution.name).toBe('intro-health-project-ticket-01234')
  })

  it('ignores a named directory that does not exist, so a generated workspace is prepared instead', () => {
    const missing = join(workspace, 'absent')
    expect(ticketExecution(ticket, accept({ path: missing }), settings, '/state').directory)
      .toBe(join('/root', 'intro-health-project-ticket-01234'))
  })

  it('ignores a relative path and a path that is a file', () => {
    expect(ticketExecution(ticket, accept({ path: 'relative/dir' }), settings, '/state').directory)
      .toBe(join('/root', 'intro-health-project-ticket-01234'))
    expect(ticketExecution(ticket, accept({ path: '/etc/hosts' }), settings, '/state').directory)
      .toBe(join('/root', 'intro-health-project-ticket-01234'))
  })

  it('accepts the filesystem root and a nested existing directory', () => {
    const nested = join(workspace, 'a', 'b')
    mkdirSync(nested, { recursive: true })
    expect(ticketExecution(ticket, accept({ path: nested }), settings, '/state').directory).toBe(nested)
    expect(ticketExecution(ticket, accept({ path: '/' }), settings, '/state').directory).toBe('/')
  })

  it('runs a routed accept in the directory it names, end to end through the tool', async () => {
    running = await startRuntime()
    const target = mkdtempSync(join(tmpdir(), 'sa-routed-'))
    const trigger = feishu('1', '@bot 介绍一下健康项目')
    running.runtime.receive(trigger)
    await running.runtime.idle()
    const result = await running.route({ kind: 'accept', trigger_id: trigger.id, title: '介绍健康项目', worktree_name: 'intro-health',
      worktree_path: target, acknowledgement: '收到，看一下健康项目。' })
    await running.runtime.idle()
    const ticket = running.runtime.store.tickets.get((result.ticket as { ticket_id: string }).ticket_id)!
    expect(ticket.execution?.directory).toBe(target)
  })

  it('falls back to a generated directory when the routed accept names none', async () => {
    running = await startRuntime()
    const trigger = feishu('1', '@bot 修一下回归')
    running.runtime.receive(trigger)
    await running.runtime.idle()
    const result = await running.route({ kind: 'accept', trigger_id: trigger.id, title: '修复回归', worktree_name: 'fix-regression',
      acknowledgement: '收到，修复回归。' })
    await running.runtime.idle()
    const ticket = running.runtime.store.tickets.get((result.ticket as { ticket_id: string }).ticket_id)!
    expect(ticket.execution?.directory).not.toBe('')
    expect(ticket.execution?.name).toMatch(/^fix-regression-[0-9a-f]{12}$/)
  })
})
