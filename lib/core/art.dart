// Product drawings, ported from design/v2.html.
const Map<String, String> productArt = {
  'bread':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M10 46C4 40 8 32 16 25L38 11c9-5 18-2 18 6 0 6-5 10-11 14L26 49c-6 6-11 3-16-3Z" fill="#e2a04b"/><path d="M21 29l8 7M31 21l8 8M42 15l7 8" stroke="#fbe0ad" stroke-width="4"/></svg>',
  'croissant':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M6 44c1-8 7-12 13-12 2-9 7-14 13-14s11 5 13 14c6 0 12 4 13 12-4 4-9 2-12-2-3 4-8 6-14 6s-11-2-14-6c-3 4-8 6-12 2Z" fill="#e8a23d"/><path d="M19 32c-1 4-1 7 1 10M45 32c1 4 1 7-1 10M28 20c-3 8-3 18 0 27M36 20c3 8 3 18 0 27"/></svg>',
  'flat':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><ellipse cx="32" cy="34" rx="25" ry="19" fill="#ecbd6d"/><ellipse cx="32" cy="32" rx="18" ry="12" stroke="#c88a3a"/><path d="M24 28h.1M36 25h.1M41 34h.1M29 37h.1" stroke="#8a5a22" stroke-width="4"/></svg>',
  'egg':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M23 12c8 0 15 14 15 23a15 15 0 0 1-30 0c0-9 7-23 15-23Z" fill="#fff6e6"/><path d="M44 23c7 0 13 12 13 19a13 12 0 0 1-26 0c0-7 6-19 13-19Z" fill="#e9b98a"/></svg>',
  'milk':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M17 14h30l-2 7c6 8 8 17 5 31H14c-3-14-1-23 5-31Z" fill="#fff"/><path d="M19 21h26"/><path d="M15 36c11-6 23 6 34 0v10c-11 6-23-6-34 0Z" fill="#4f9be0"/></svg>',
  'cheese':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M6 36L40 14c10 2 17 10 18 22v14H6Z" fill="#ffd451"/><path d="M6 36h52"/><circle cx="20" cy="43" r="3.5" fill="#e0a315"/><circle cx="40" cy="43" r="4.5" fill="#e0a315"/><circle cx="38" cy="27" r="3.5" fill="#e0a315"/></svg>',
  'olive':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><ellipse cx="23" cy="39" rx="13" ry="16" transform="rotate(-24 23 39)" fill="#6f8f2c"/><ellipse cx="44" cy="40" rx="11" ry="14" transform="rotate(22 44 40)" fill="#3d2b45"/><path d="M30 24c3-9 10-13 21-13-3 9-10 13-21 13Z" fill="#7fb046"/></svg>',
  'potato':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M12 40C8 27 21 14 38 16s22 17 14 27-35 14-40-3Z" fill="#d9ab6a"/><path d="M24 29h.1M40 26h.1M35 40h.1M22 42h.1M47 37h.1" stroke="#8d6432" stroke-width="4"/></svg>',
  'tomato':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><circle cx="32" cy="37" r="21" fill="#e5432f"/><path d="M32 18l5 6 10-2-7 8-8-4-8 4-7-8 10 2Z" fill="#4e9a3b"/><path d="M32 18v-8M19 36c1-5 4-8 7-9" /><path d="M19 36c1-5 4-8 7-9" stroke="#ff9a86"/></svg>',
  'onion':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M32 12c3 10 22 14 22 28 0 10-10 15-22 15s-22-5-22-15c0-14 19-18 22-28Z" fill="#c9739b"/><path d="M32 18c-8 10-12 24-6 36M32 18c8 10 12 24 6 36M27 58v3M37 58v3"/></svg>',
  'banana':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M50 10c8 22-6 43-38 40-3-1-4-5-1-7 22-2 33-13 32-32Z" fill="#ffd93b"/><path d="M50 10l-8-2 1 8M47 17c0 17-13 28-32 29"/></svg>',
  'orange':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><circle cx="32" cy="38" r="20" fill="#f7941d"/><path d="M32 18c2-8 9-11 18-9-3 8-9 11-18 9Z" fill="#5aa33c"/><path d="M22 36c1-5 4-8 8-9" stroke="#ffd08a" stroke-width="3.5"/></svg>',
  'water':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M26 6h12v9c7 4 8 8 8 14v26a4 4 0 0 1-4 4H22a4 4 0 0 1-4-4V29c0-6 1-10 8-14Z" fill="#bfe6ff"/><path d="M18 33h28v13H18Z" fill="#2f86d1"/><path d="M26 11h12"/></svg>',
  'soda':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><rect x="18" y="10" width="28" height="48" rx="7" fill="#d8352f"/><path d="M18 19h28M18 49h28"/><path d="M19 40c9-12 17 2 26-10" stroke="#fff" stroke-width="5"/></svg>',
  'coffee':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M17 16h30l3 40H14Z" fill="#7a4a2e"/><path d="M17 16l2-8h26l2 8" fill="#a86b45"/><ellipse cx="32" cy="37" rx="9" ry="12" transform="rotate(30 32 37)" fill="#e9c79a"/><path d="M37 27c-9 5 0 13-10 20"/></svg>',
  'sugar':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M15 18h34v38H15Z" fill="#fff"/><path d="M15 18l5-9h24l5 9"/><path d="M15 30h34v13H15Z" fill="#ef6c8f"/></svg>',
  'oil':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M16 22l8-8h18l8 8v34H16Z" fill="#f6c52e"/><path d="M27 14V7h11v7"/><path d="M16 32h34v14H16Z" fill="#fff"/><path d="M33 34c4 4 4 8 0 9-4-1-4-5 0-9Z" fill="#f6c52e"/></svg>',
  'semoule':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M20 18h24c8 12 10 26 6 38H14c-4-12-2-26 6-38Z" fill="#efe0bd"/><path d="M20 18l-3-8h30l-3 8Z" fill="#d6c296"/><path d="M32 46V30M32 34l-6-5M32 34l6-5M32 41l-6-5M32 41l6-5"/></svg>',
  'box':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M12 22l20-10 20 10v22L32 54 12 44Z" fill="#d9a766"/><path d="M12 22l20 10 20-10M32 32v22M22 17l20 10"/></svg>',
  'clean':
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" stroke="#2b2118" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" fill="none"><path d="M22 24h18l4 8v24H18V32Z" fill="#7fd0c4"/><path d="M26 24v-8h10v8M26 16H16v6M36 16h6"/><path d="M18 38h26v10H18Z" fill="#fff"/></svg>',
};
