export function register(on) {
  on('ui.key', { component: 'Prompt', key: 'o', ctrl: true }, async ($, event, next) => {
    if (event.shift || event.meta) return next(event)

    await $.command.run({ command: 'focus' })
    return {}
  })
}
