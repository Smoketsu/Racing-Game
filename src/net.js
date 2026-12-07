// The phone's connection to the game server (server.js).

// Opens a WebSocket to the server this page was loaded from.
//   onMessage - called with each parsed message from the server
//   onClose   - called when the connection ends or cannot be made
// Returns { send(message), close() }. Messages sent before the connection opens are queued.
export function openSocket(onMessage, onClose) {
  const ws = new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/ws`);
  const queue = []; // messages waiting for the connection to open
  ws.onopen = () => { for (const m of queue.splice(0)) ws.send(m); };
  ws.onmessage = (e) => onMessage(JSON.parse(e.data));
  ws.onclose = onClose;
  return {
    send(message) {
      const text = JSON.stringify(message);
      if (ws.readyState === WebSocket.OPEN) ws.send(text);
      else if (ws.readyState === WebSocket.CONNECTING) queue.push(text);
    },
    close() { ws.onclose = null; ws.close(); },
  };
}
