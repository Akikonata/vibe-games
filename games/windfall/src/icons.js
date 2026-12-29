const paths = {
  seal: '<path d="M24 1 41 24 24 47 7 24Z" fill="none" stroke="currentColor" stroke-width="2"/><path d="m24 6 4 14 14 4-14 4-4 14-4-14-14-4 14-4Z"/><path d="M24 17 27 24 24 31 21 24Z" fill="#553014"/>',
  blade:
    '<path d="m13 28 18-19 14-6-6 14-19 18-1-3 18-18-2 1-18 16ZM5 22l9 3 9 9 3 9-6-7-3-1L9 44l-1-3-4-2 9-9-1-3ZM3 40l5 5-5 1Z"/><path d="M2 16C14 4 27 4 32 5L22 8 10 13ZM43 18C43 30 36 36 29 42L35 39C40 34 46 28 46 18Z" opacity=".76"/>',
  skill:
    '<path d="M23 3C8 5 1 20 9 32c-3-12 7-21 18-19l-4-4c9 0 15 6 18 11C39 10 32 5 23 3Zm1 42c13 0 24-14 17-27 1 12-7 19-17 18l3 4c-9 0-15-6-18-12 2 10 8 16 15 17ZM6 5 18 6 7 15Zm35 37-10-1 11-8Z"/><path d="m24 13 3 8 9 3-9 3-3 8-3-8-9-3 9-3Z" fill="#fff4a7"/>',
  dash: '<circle cx="33" cy="9" r="4.5"/><path d="m12 14 11-3 7 4 6 7 8-4-1 5-9 5-6-6-4 6 8 4-5 13h-4l2-10-10-5 5-10 3-3-8 1-7 5Zm0 17 5 3-6 6H1l1-4 7-1ZM1 26h14l-3 3H4ZM0 11h14L9 9H3Z"/>',
  potion:
    '<path d="m17 6 3-4h8l3 4-2 4H19Z" fill="#ffc461"/><path d="M17 11h14v4h-2v4c14 8 10 23-1 25h-8C8 42 5 27 19 19v-4h-2Z" fill="none" stroke="currentColor" stroke-width="2.5"/><path d="M13 30q4-4 11-1t11-1c2 8-4 14-11 14s-13-5-11-12" fill="#ff6552"/><path d="M23 30v3h-3v2h3v3h2v-3h3v-2h-3v-3Z"/><path d="m13 15 1-4 4-1-4-1-1-4-1 4-4 1 4 1Z"/>',
  jump: '<path d="M3 26 24 4l21 22-21-12ZM13 42l11-22 11 22-11-5Z"/>',
  pause: '<rect x="11" y="8" width="9" height="32" rx="2"/><rect x="28" y="8" width="9" height="32" rx="2"/>',
  sound:
    '<path d="M5 17h8L25 7v34L13 31H5Z"/><path d="M31 15q8 9 0 18m5-24q14 15 0 30" fill="none" stroke="currentColor" stroke-width="3.5" stroke-linecap="round"/>',
  mute: '<path d="M5 17h8L25 7v34L13 31H5Zm25 1 3-3 5 6 5-6 3 3-6 6 6 6-3 3-5-6-5 6-3-3 6-6Z"/>',
  mouse:
    '<rect x="10" y="3" width="28" height="42" rx="14" fill="none" stroke="currentColor" stroke-width="3.5"/><rect x="22" y="10" width="4" height="11" rx="2"/>',
  target:
    '<circle cx="24" cy="24" r="15" stroke="currentColor" stroke-width="3" fill="none"/><path d="M22 1h4v12h-4ZM22 35h4v12h-4ZM1 22h12v4H1Zm34 0h12v4H35Z"/><circle cx="24" cy="24" r="5"/>',
  swap: '<path d="M6 16h24V9l12 10-12 9v-7H6Zm36 11H18v-7L6 30l12 10v-7h24Z"/>'
}
export const icon = (id) =>
  '<svg viewBox="0 0 48 48" fill="currentColor" aria-hidden="true">' + paths[id] + '</svg>'
