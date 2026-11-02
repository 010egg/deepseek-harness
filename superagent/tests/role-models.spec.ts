import { expect, it, vi } from 'vitest'
import { Context } from '@deepseek-ai/cordis'
import { AgentModel, modelSelectionProjectionDefinition, type Agent, type AgentOptions } from '@deepseek-ai/dsh-agent'
import { Session, SessionId } from '@deepseek-ai/dsh-session'
import { ReasoningEffortId } from '@deepseek-ai/dsh-llm'
import { initializeRoleModel } from '../src/app/role-models.ts'

/** A brand-new Session whose Agent model, as DSH builds it, falls back to the host default until a selection is recorded. */
function fixture() {
  const ctx = new Context()
  const resolve = vi.fn(async (value: unknown) => value)
  const flush = vi.fn(async () => {})
  ctx.reflect.provide('llm', { resolveCallConfig: resolve })
  ctx.reflect.provide('sessionPersistence', { flush })
  const session = Session.create(SessionId('role-model'))
  const agent = { ctx, session } as unknown as Agent
  const definition = modelSelectionProjectionDefinition
  const state = () => session.snapshotEvents().reduce((current, event) => definition.apply(current, event), definition.init(session.header, 0 as never))
  const host = { provider: 'host', model: 'default', reasoningEffort: ReasoningEffortId('high') } as unknown as AgentOptions
  const model = new AgentModel(state, session, host)
  return { ctx, agent, session, model, resolve, flush }
}

it('makes the role model the next request\'s model without saving the host default', async () => {
  const { ctx, agent, model, flush } = fixture()
  await initializeRoleModel(ctx, agent, { provider: 'worker-provider', model: 'worker-model' })
  expect(model.current()).toEqual({ provider: 'worker-provider', model: 'worker-model' })
  expect(flush).toHaveBeenCalledOnce()
})

it('lets a later explicit selection win', async () => {
  const { ctx, agent, model } = fixture()
  await initializeRoleModel(ctx, agent, { provider: 'worker', model: 'one' })
  model.select({ provider: 'manual', model: 'two', reasoningEffort: ReasoningEffortId('low') })
  expect(model.current()).toEqual({ provider: 'manual', model: 'two', reasoningEffort: 'low' })
})

it.each(['header', 'selection'])('preserves a resumed Session with an existing %s', async kind => {
  const { ctx, agent, session, resolve } = fixture()
  const existing = { provider: 'existing', model: 'keep' }
  if (kind === 'header') session.append('request/header', { header: { config: existing }, reason: 'initial' } as never)
  else session.append('model/selection', existing)
  await initializeRoleModel(ctx, agent, { provider: 'worker', model: 'new' })
  expect(resolve).not.toHaveBeenCalled()
})

it('inherits the host when unset and fails an unavailable route before recording a selection', async () => {
  const { ctx, agent, session, model, resolve } = fixture()
  await initializeRoleModel(ctx, agent, null)
  expect(model.current()).toMatchObject({ provider: 'host', model: 'default' })
  resolve.mockRejectedValueOnce(new Error('unknown provider'))
  await expect(initializeRoleModel(ctx, agent, { provider: 'unknown', model: 'x' })).rejects.toThrow('unknown provider')
  expect(session.snapshotEvents().some(event => event.type === 'model/selection')).toBe(false)
})
