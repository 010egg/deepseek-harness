import type { PluginInventoryLocaleKey } from './locales.ts'

/** Stable user-facing category assigned to one inventory module. */
export type PluginCategory =
  | 'agent'
  | 'automation'
  | 'execution'
  | 'data'
  | 'web'
  | 'browser'
  | 'system'
  | 'other'

/** Category order used by the grouped inventory. */
export const PLUGIN_CATEGORY_ORDER = [
  'agent', 'automation', 'execution', 'data', 'web', 'browser', 'system', 'other',
] as const satisfies readonly PluginCategory[]

const CATEGORY_COPY = {
  agent: ['categoryAgent', 'categoryAgentDescription'],
  automation: ['categoryAutomation', 'categoryAutomationDescription'],
  execution: ['categoryExecution', 'categoryExecutionDescription'],
  data: ['categoryData', 'categoryDataDescription'],
  web: ['categoryWeb', 'categoryWebDescription'],
  browser: ['categoryBrowser', 'categoryBrowserDescription'],
  system: ['categorySystem', 'categorySystemDescription'],
  other: ['categoryOther', 'categoryOtherDescription'],
} as const satisfies Record<PluginCategory, readonly [PluginInventoryLocaleKey, PluginInventoryLocaleKey]>

const BUILTIN_MODULES = {
  agent: [
    '@deepseek-ai/dsh-llm', '@deepseek-ai/dsh-session-title',
    '@deepseek-ai/dsh-session-title-first-prompt-llm', '@deepseek-ai/dsh-agent',
    '@deepseek-ai/dsh-agent-default-model', '@deepseek-ai/dsh-llm-retry',
    '@deepseek-ai/dsh-llm-pi-ai', '@deepseek-ai/dsh-agent-instructions',
    '@deepseek-ai/dsh-token-meter', '@deepseek-ai/dsh-compaction-basic',
    '@deepseek-ai/dsh-compaction-tool-result-pruner', '@deepseek-ai/dsh-repeat-tool-reminder',
    '@deepseek-ai/dsh-system-prompt', '@deepseek-ai/dsh-agent-loop',
    '@deepseek-ai/dsh-llm-deepseek', '@deepseek-ai/dsh-agent-presets',
  ],
  automation: [
    '@deepseek-ai/dsh-user-questions', '@deepseek-ai/dsh-jobs-local',
    '@deepseek-ai/dsh-tool-bash', '@deepseek-ai/dsh-tool-pwsh', '@deepseek-ai/dsh-tool-jobs',
    '@deepseek-ai/dsh-tool-fs', '@deepseek-ai/dsh-tool-fs-search', '@deepseek-ai/dsh-skill',
    '@deepseek-ai/dsh-skill-filesystem', '@deepseek-ai/dsh-skill-badge',
    '@deepseek-ai/dsh-tool-skill', '@deepseek-ai/dsh-commands', '@deepseek-ai/dsh-command-feedback',
    '@deepseek-ai/dsh-goal', '@deepseek-ai/dsh-goal-round-driver', '@deepseek-ai/dsh-command-goal',
    '@deepseek-ai/dsh-plan-mode', '@deepseek-ai/dsh-command-compact', '@deepseek-ai/dsh-subagent',
    '@deepseek-ai/dsh-subagent-spawn-in-process', '@deepseek-ai/dsh-subagent-fork-in-process',
    '@deepseek-ai/dsh-tool-subagent-control', '@deepseek-ai/dsh-tool-subagent-control/list-agents',
    '@deepseek-ai/dsh-tool-subagent', '@deepseek-ai/dsh-tool-subagent-report',
    '@deepseek-ai/dsh-workflow-worker-thread', '@deepseek-ai/dsh-tool-workflow',
    '@deepseek-ai/dsh-tool-todo', '@deepseek-ai/dsh-tool-goal', '@deepseek-ai/dsh-tool-ralph',
    '@deepseek-ai/dsh-tool-str-replace-editor', '@deepseek-ai/dsh-web',
    '@deepseek-ai/dsh-web-search-deepseek', '@deepseek-ai/dsh-tool-web', '@deepseek-ai/dsh-tools',
  ],
  execution: [
    '@deepseek-ai/dsh-subprocess-local', '@deepseek-ai/dsh-sandbox-local',
    '@deepseek-ai/dsh-sandbox-policy', '@deepseek-ai/dsh-bash-sandbox',
    '@deepseek-ai/dsh-pwsh-sandbox', '@deepseek-ai/dsh-user-approval',
    '@deepseek-ai/dsh-permission-presets', '@deepseek-ai/dsh-shell-env',
    '@deepseek-ai/dsh-fs-observation-policy', '@deepseek-ai/dsh-tool-call-timeout-policy',
    '@deepseek-ai/dsh-fs-sandbox', '@deepseek-ai/dsh-code-runtime-worker-thread',
  ],
  data: [
    '@deepseek-ai/dsh-session', '@deepseek-ai/dsh-settings-file', '@deepseek-ai/dsh-credentials-local',
    '@deepseek-ai/dsh-session-persistence-jsonl', '@deepseek-ai/dsh-attachment-local',
    '@deepseek-ai/dsh-session-query-sqlite', '@deepseek-ai/dsh-session-projection',
    '@deepseek-ai/dsh-session-telemetry-otel', '@deepseek-ai/dsh-spill-local',
    '@deepseek-ai/dsh-spill-policy', '@deepseek-ai/dsh-session-checkpoint-policy',
    '@deepseek-ai/dsh-storage', '@deepseek-ai/dsh-storage-json', '@deepseek-ai/dsh-storage-domain',
    '@deepseek-ai/dsh-message-feedback', '@deepseek-ai/dsh-session-log-export', '@deepseek-ai/dsh-workspace',
    '@deepseek-ai/dsh-session-projection-cache', '@deepseek-ai/dsh-session-reference',
    '@deepseek-ai/dsh-file-reference-local', '@deepseek-ai/dsh-session-stats',
  ],
  web: [
    '@deepseek-ai/dsh-host-directory-picker-auto', '@deepseek-ai/dsh-host-plugin-inventory',
    '@deepseek-ai/dsh-host-apiproxy', '@deepseek-ai/dsh-cordis-host-runner',
    '@deepseek-ai/dsh-web-app/startup', '@deepseek-ai/dsh-host-webserver', '@deepseek-ai/dsh-web-app',
  ],
  browser: [
    '@deepseek-ai/dsh-client-hmr', '@deepseek-ai/dsh-client-modules',
    '@deepseek-ai/dsh-client-connection', '@deepseek-ai/dsh-api-remotes',
    '@deepseek-ai/dsh-client-runtime', '@deepseek-ai/dsh-cordis-client-runner',
    '@deepseek-ai/dsh-client-ui-theme', '@deepseek-ai/dsh-client-locale',
    '@deepseek-ai/dsh-client-ui-layout', '@deepseek-ai/dsh-client-ui-renderer',
    '@deepseek-ai/dsh-client-ui-sidebar', '@deepseek-ai/dsh-client-ui-settings',
    '@deepseek-ai/dsh-client-ui-settings-general', '@deepseek-ai/dsh-client-ui-settings-models',
    '@deepseek-ai/dsh-client-ui-settings-plugin-inventory', '@deepseek-ai/dsh-client-ui-conversation',
    '@deepseek-ai/dsh-client-ui-brand-official', '@deepseek-ai/dsh-client-ui-attachment',
    '@deepseek-ai/dsh-client-ui-tool', '@deepseek-ai/dsh-client-ui-cordis',
    '@deepseek-ai/dsh-client-ui-workflow-run', '@deepseek-ai/dsh-client-ui-deliverables',
    '@deepseek-ai/dsh-client-ui-workspace', '@deepseek-ai/dsh-client-ui-input-trigger',
    '@deepseek-ai/dsh-client-ui-commands', '@deepseek-ai/dsh-client-ui-skill',
    '@deepseek-ai/dsh-client-ui-subagent', '@deepseek-ai/dsh-client-ui-reference',
    '@deepseek-ai/dsh-client-ui-jobs', '@deepseek-ai/dsh-client-ui-goal',
    '@deepseek-ai/dsh-client-ui-message-feedback', '@deepseek-ai/dsh-client-ui-model-selection',
    '@deepseek-ai/dsh-client-ui-permission-presets', '@deepseek-ai/dsh-client-ui-agent-preset',
    '@deepseek-ai/dsh-client-ui-settings-plugins', '@deepseek-ai/dsh-client-ui-plan',
    '@deepseek-ai/dsh-client-ui-user-questions', '@deepseek-ai/dsh-client-ui-trajectory',
  ],
  system: [
    '@deepseek-ai/cordis-plugin-timer', '@deepseek-ai/cordis-plugin-hmr',
    '@deepseek-ai/dsh-typert-registry', '@deepseek-ai/dsh-typert-loader', '@deepseek-ai/dsh-api-gateway',
  ],
} as const satisfies Record<Exclude<PluginCategory, 'other'>, readonly string[]>

const CATEGORY_BY_MODULE = new Map<string, PluginCategory>(
  Object.entries(BUILTIN_MODULES).flatMap(([category, modules]) => (
    modules.map(moduleName => [moduleName, category as PluginCategory] as const)
  )),
)

/**
 * Resolve localized heading and description keys for one category.
 * @param category - Stable category identifier.
 * @returns Heading and description locale keys.
 */
export function pluginCategoryCopy(
  category: PluginCategory,
): readonly [PluginInventoryLocaleKey, PluginInventoryLocaleKey] {
  return CATEGORY_COPY[category]
}

/**
 * Classify an exact built-in module specifier without interpreting Loader ids.
 * @param moduleName - Exact Loader module specifier.
 * @returns Built-in category, or `other` for custom and unknown modules.
 */
export function pluginCategoryOf(moduleName: string): PluginCategory {
  return CATEGORY_BY_MODULE.get(moduleName) ?? categoryByPrefix(moduleName) ?? 'other'
}

/**
 * Built-in modules the exact list does not name fall back to their package-name family, so a module added after the
 * list was written lands with its siblings instead of in Other plugins. The first matching prefix wins.
 */
const PREFIX_CATEGORIES: readonly (readonly [string, PluginCategory])[] = [
  ['@deepseek-ai/dsh-client-', 'browser'],
  ['@deepseek-ai/dsh-tool-', 'automation'],
  ['@deepseek-ai/dsh-command-', 'automation'],
  ['@deepseek-ai/dsh-schedule', 'automation'],
  ['@deepseek-ai/dsh-skill', 'automation'],
  ['@deepseek-ai/dsh-subagent', 'automation'],
  ['@deepseek-ai/dsh-workflow', 'automation'],
  ['@deepseek-ai/dsh-goal', 'automation'],
  ['@deepseek-ai/dsh-mcp', 'automation'],
  ['@deepseek-ai/dsh-computer-use', 'automation'],
  ['@deepseek-ai/dsh-browser-use', 'automation'],
  ['@deepseek-ai/dsh-llm', 'agent'],
  ['@deepseek-ai/dsh-agent', 'agent'],
  ['@deepseek-ai/dsh-compaction', 'agent'],
  ['@deepseek-ai/dsh-persona', 'agent'],
  ['@deepseek-ai/dsh-sandbox', 'execution'],
  ['@deepseek-ai/dsh-subprocess', 'execution'],
  ['@deepseek-ai/dsh-shell', 'execution'],
  ['@deepseek-ai/dsh-permission', 'execution'],
  ['@deepseek-ai/dsh-terminal', 'execution'],
  ['@deepseek-ai/dsh-session', 'data'],
  ['@deepseek-ai/dsh-storage', 'data'],
  ['@deepseek-ai/dsh-settings', 'data'],
  ['@deepseek-ai/dsh-credentials', 'data'],
  ['@deepseek-ai/dsh-attachment', 'data'],
  ['@deepseek-ai/dsh-host-', 'web'],
  ['@deepseek-ai/dsh-api-', 'web'],
  ['@deepseek-ai/dsh-web-app', 'web'],
  ['@deepseek-ai/dsh-plugin-', 'system'],
  ['@deepseek-ai/cordis-plugin-', 'system'],
]
function categoryByPrefix(moduleName: string): PluginCategory | undefined {
  return PREFIX_CATEGORIES.find(([prefix]) => moduleName.startsWith(prefix))?.[1]
}
