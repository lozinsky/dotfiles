import { execFileSync } from 'node:child_process';
import type { ExtensionReviewSnapshotNote, HunkExtensionAPI } from 'hunkdiff/extension';

function formatRange(side: string, range?: readonly [number, number]) {
  if (!range) {
    return '';
  }

  return range[0] === range[1] ? ` ${side}:${range[0]}` : ` ${side}:${range[0]}-${range[1]}`;
}

function formatNote(note: ExtensionReviewSnapshotNote, path: string) {
  const where = `${path}${formatRange('new', note.anchor.newRange)}${formatRange('old', note.anchor.oldRange)}`;
  const parent = note.parentId ? ` (reply to ${note.parentId})` : '';
  const body = [note.summary, note.rationale].filter(Boolean).join('\n\n').replaceAll('\n', '\n  ');

  return `${note.id} ${where}${parent}: ${body}`;
}

function getSessionId() {
  const { sessions }: { sessions: { pid: number; sessionId: string }[] } = JSON.parse(
    execFileSync('hunk', ['session', 'list', '--json'], { encoding: 'utf8' }),
  );

  return sessions.find((session) => session.pid === process.pid)?.sessionId;
}

export default function sendToAgent(hunk: HunkExtensionAPI) {
  const block = process.env.HUNK_CALLBACK_BLOCK;
  const pid = process.env.HUNK_CALLBACK_PID;
  const program = process.env.HUNK_CALLBACK_PROGRAM;

  if (!block || !pid || !program) {
    return;
  }

  const sent = new Map<string, string>();
  const target = ['-s', block, '-b', block];

  function pasteAndEnter(message: string) {
    const { modes }: { modes: { name: string; set: boolean }[] } = JSON.parse(
      execFileSync('rex', ['block', 'call', ...target, 'modes'], { encoding: 'utf8' }),
    );

    if (!modes.some((mode) => mode.name === 'bracketed_paste' && mode.set)) {
      throw new Error('Bracketed paste is disabled in the agent pane');
    }

    const { foreground }: { foreground?: { name: string; pid: number } | null } = JSON.parse(
      execFileSync('rex', ['block', 'call', ...target, 'process'], { encoding: 'utf8' }),
    );

    if (!foreground || foreground.name !== program || String(foreground.pid) !== pid) {
      throw new Error('The original agent is no longer in the foreground');
    }

    const input = `\x1b[200~${message.replaceAll('\x1b', '')}\x1b[201~\r`;
    execFileSync('rex', ['send', ...target], { input });
  }

  hunk.registerCommand({ id: 'send-to-agent', title: 'Send review to agent', key: 'S' }, (ctx) => {
    const snapshot = ctx.review.snapshot();

    if (!snapshot) {
      ctx.notify('The review is unavailable', 'error');
      return;
    }

    const paths = new Map(snapshot.files.map((file) => [file.fileKey, file.path]));
    const notes = snapshot.notes
      .flatMap((note) => {
        const path = paths.get(note.fileKey);

        return note.source === 'user' && path !== undefined ? [{ id: note.id, text: formatNote(note, path) }] : [];
      })
      .filter((note) => sent.get(note.id) !== note.text);

    if (!notes.length) {
      ctx.notify('No new or edited notes');
      return;
    }

    try {
      const sessionId = getSessionId();

      if (!sessionId) {
        ctx.notify('Cannot find this Hunk session', 'error');
        return;
      }

      const message = [
        'Reply to each Hunk note in its language using this command.',
        `hunk session comment add ${sessionId} --reply-to <note-id> --summary '<reply>'`,
        ...notes.map((note) => note.text),
      ].join('\n');

      pasteAndEnter(message);
    } catch (error) {
      ctx.notify(`Review submission failed: ${error}`, 'error');
      return;
    }

    for (const note of notes) {
      sent.set(note.id, note.text);
    }

    ctx.notify('Review sent to agent pane');
  });
}
