/* A phone that has slept, or walked from one network to another, can hold a line that looks open and carries nothing.
   Phoenix asks every 30 s and waits 30 s for an answer, and until then every tap is lost. So the line is tried when you
   come back and when you tap, and one that doesn't answer is replaced at once. */
const ANSWERS = 3000 // ms

export const keepAlive = socket => {
  let trying = null
  const tried = () => {
    clearTimeout(trying)
    trying = null
  }
  const attempt = () => {
    // Long polling notices for itself.
    if (trying || document.hidden || !socket.isConnected() || socket.conn.skipHeartbeat) return
    const line = socket.conn
    trying = setTimeout(() => {
      trying = null
      if (document.hidden || socket.conn !== line || !socket.isConnected()) return
      // What Phoenix does when its own question isn't answered. It has no public name for it.
      socket.pendingHeartbeatRef ||= "alive"
      socket.heartbeatTimeout()
    }, ANSWERS)
    socket.ping(tried)
  }
  document.addEventListener("visibilitychange", () => document.hidden ? tried() : attempt())
  window.addEventListener("online", attempt)
  document.addEventListener("click", attempt, true)
}
