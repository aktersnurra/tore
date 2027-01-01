/* What a hook asks the server always comes to an end, also when the line goes down (`pushEvent` alone may wait for good,
   or forget). What's asked while it's down waits until it's back. What was on its way may have got there, so it fails;
   but a question in `reads`, which changes nothing, is asked once more.

   The hook calls `down` from its `disconnected` and `up` from its `reconnected`. `up` answers whether a change was lost. */
export const asker = (hook, reads = []) => {
  const held = [], sent = new Set()
  let down = false, lost = false
  const send = question => {
    const attempt = {question}, {event, payload, done, failed} = question
    sent.add(attempt)
    // Given up on, its answer no longer counts.
    hook.pushEvent(event, payload).then(
      reply => sent.delete(attempt) && done(reply || {}),
      error => sent.delete(attempt) && failed(error),
    )
  }
  return {
    ask: (event, payload) => new Promise((done, failed) => {
      const question = {event, payload, done, failed}
      down ? held.push(question) : send(question)
    }),
    down() {
      down = true
      for (const {question} of sent) {
        if (reads.includes(question.event) && !question.again) {
          question.again = true
          held.push(question)
        } else {
          lost ||= !reads.includes(question.event)
          question.failed(new Error(`the line went down: ${question.event}`))
        }
      }
      sent.clear()
    },
    up() {
      const was = lost
      down = lost = false
      held.splice(0).forEach(send)
      return was
    },
  }
}
