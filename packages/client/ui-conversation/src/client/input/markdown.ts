/** Browser-local Markdown imports; file bytes become ordinary editable message text. */

/** Safety ceiling for a Markdown import and the resulting UTF-8 draft, including filenames. */
export const MARKDOWN_DRAFT_MAX_BYTES = 1024 * 1024

/**
 * Recognize Markdown by extension even when the browser supplies no MIME type.
 * @param file - user-selected browser file.
 * @returns whether the file has a Markdown extension.
 */
export function isMarkdownFile(file: File): boolean {
  return /\.(md|markdown)$/i.test(file.name)
}

/**
 * Read one UTF-8 file, cancelling the browser reader with its owning import.
 * @param file - Markdown source file.
 * @param signal - import lifetime.
 * @returns complete decoded text, never a truncated prefix.
 */
function readText(file: File, signal: AbortSignal): Promise<string> {
  return new Promise((resolve, reject) => {
    if (signal.aborted) { reject(signal.reason); return }
    const reader = new FileReader()
    const abort = (): void => { reader.abort() }
    const cleanup = (): void => { signal.removeEventListener('abort', abort) }
    reader.onload = () => { cleanup(); resolve(reader.result as string) }
    reader.onerror = () => { cleanup(); reject(reader.error) }
    reader.onabort = () => { cleanup(); reject(signal.reason) }
    signal.addEventListener('abort', abort, { once: true })
    reader.readAsText(file, 'UTF-8')
  })
}

/**
 * Preserve drop order and filenames while reading an all-or-nothing Markdown batch.
 * @param files - Markdown files in their original drop order.
 * @param signal - cancelled when the composer or session goes away.
 * @returns filename-labeled bodies to append to the editable draft.
 */
export async function readMarkdownFiles(files: readonly File[], signal: AbortSignal): Promise<string> {
  const parts: string[] = []
  for (const file of files) {
    const text = await readText(file, signal)
    parts.push(`# ${file.name}\n\n${text}`)
  }
  return parts.join('\n\n')
}
