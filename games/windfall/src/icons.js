const paths = {
  seal: '<path d="M24 1 41 24 24 47 7 24Z" fill="none" stroke="currentColor" stroke-width="2"/><path d="m24 6 4 14 14 4-14 4-4 14-4-14-14-4 14-4Z"/><path d="M24 17 27 24 24 31 21 24Z" fill="#553014"/>',
  blade:
    '<path d="m13 28 18-19 14-6-6 14-19 18-1-3 18-18-2 1-18 16ZM5 22l9 3 9 9 3 9-6-7-3-1L9 44l-1-3-4-2 9-9-1-3ZM3 40l5 5-5 1Z"/><path d="M2 16C14 4 27 4 32 5L22 8 10 13ZM43 18C43 30 36 36 29 42L35 39C40 34 46 28 46 18Z" opacity=".76"/>',
  bow: '<path d="M3 5Q13 11 23 13L35 25Q37 35 43 45L8 40Z" fill="none" stroke="currentColor" stroke-width="1.7"/><path d="M1 3Q10 6 23 9L39 25Q42 38 45 47L36 37L31 26L22 17L11 12Z"/><path d="M2 38L10 36L34 12L29 10L46 2L38 19L36 14L12 38L10 46L7 41L2 46L7 39Z"/>',
  shaft:
    '<path d="M41 2L46 5L42 11L41 7L35 10L33 6ZM22 12C11 25 30 36 39 20C34 36 29 28 23 32L16 24C17 16 17 13 22 12Z"/><path d="M3 45L5 39L22 22L26 26L9 43ZM15 25L24 34L17 32L13 28Z"/><path d="M32 7L35 14L42 17L35 20L32 27L29 20L22 17L29 14Z" fill="#fff9cc"/>',
  daggers:
    '<path d="M3 3L14 8L31 28L28 31L10 12L27 33L25 34L7 16ZM23 39L25 32L31 26L39 23L33 31L44 41L41 44L30 33Z"/><path d="M45 3L41 16L30 26L26 21L38 11L25 20L23 18L34 8ZM24 39L18 33L7 44L4 41L15 30L9 23L15 25L22 32Z"/>',
  ice: '<path d="M24 3V45M18 8L24 14L30 8M18 40L24 34L30 40M6 14L42 34M7 21L15 19L13 11M41 27L33 29L35 37M42 14L6 34M41 21L33 19L35 11M7 27L15 29L13 37" fill="none" stroke="currentColor" stroke-width="3.4" stroke-linecap="round"/><path d="M24 15L32 24L24 33L16 24Z" fill="#c1faff"/>',
  pierce:
    '<path d="M1 44L28 14L20 11L46 2L37 29L34 20ZM2 29L18 13L22 16ZM19 46L35 30L32 26Z"/><path d="M7 7L9 12L14 14L9 16L7 21L5 16L0 14L5 12ZM40 29L42 34L47 36L42 38L40 43L38 38L33 36L38 34Z" fill="#c6ffde"/>',
  stars:
    '<path d="M46 1L32 23L30 16L24 13ZM34 1L21 13L15 13ZM47 14L35 26L34 20Z"/><path d="M18 11L23 21L34 23L26 30L27 41L18 35L8 40L10 29L2 21L13 21Z" fill="#fff7c2"/><path d="M43 32Q49 38 27 43Q36 39 38 35ZM3 33Q4 42 22 45Q-5 45 3 33Z"/>',
  ambush:
    '<path d="M3 31Q19 9 36 4L24 14ZM3 42Q18 16 46 6L33 20ZM16 46Q24 31 45 18L37 29Z"/><path d="M12 3L14 9L20 11L14 13L12 19L10 13L4 11L10 9ZM37 31L39 36L45 38L39 40L37 46L35 40L30 38L35 36Z" fill="#ffd8eb"/>',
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
