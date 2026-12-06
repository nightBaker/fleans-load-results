// Local stand-ins for jslib.k6.io modules (that host is not reachable from this machine).
export function uuidv4() {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    return (c === 'x' ? r : (r & 0x3) | 0x8).toString(16);
  });
}
export function textSummary(data) {
  const lines = [];
  for (const [name, m] of Object.entries(data.metrics)) {
    lines.push(name + ' ' + JSON.stringify(m.values));
  }
  return lines.join('\n') + '\n';
}
