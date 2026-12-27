// Written by tools/brand/generate.mjs from tools/brand/home-scene/; run make brand after changing it.

/** Where the sky's foot is on the 400-wide frame the scene is drawn on. */
export const sceneFoot = 413;

/** The scene's parts, back to front: each its box, as left, top, right and bottom, the point it stands on where it moves, and its shapes, on the frame. */
export const sceneParts = {
  "cloud-1": {
    box: [-26.9, 94, 64.2, 137.2],
    pivot: [20, 116],
    markup:
      '<path fill="var(--home-cloud)" d="M-19.1 128.3C-26.9 120.5 -19.1 107.8 -5.4 106.8C2.5 105.8 8.3 107.8 12.3 104.8C19.1 95 40.7 94 51.5 106.8C56.4 112.7 62.2 116.6 63.2 123.4C64.2 132.3 54.4 134.2 42.6 134.2C21.1 136.2 -10.3 137.2 -19.1 128.3Z"/><path fill="none" stroke="var(--home-cloud-line)" stroke-width="3.5" stroke-linecap="round" d="M12.3 105.8C18.1 108.7 22.1 113.6 23 119.5"/>',
  },
  "cloud-2": {
    box: [298.1, 146.8, 355.8, 174],
    pivot: [328, 160],
    markup:
      '<path fill="var(--home-cloud)" d="M303.1 168.5C298.1 163.5 303.1 155.4 311.8 154.8C316.7 154.2 320.5 155.4 322.9 153.6C327.3 147.4 340.9 146.8 347.7 154.8C350.8 158.5 354.6 161 355.2 165.4C355.8 170.9 349.6 172.2 342.2 172.2C328.5 173.4 308.7 174 303.1 168.5Z"/><path fill="none" stroke="var(--home-cloud-line)" stroke-width="2.7" stroke-linecap="round" d="M322.9 154.2C326.7 156.1 329.1 159.2 329.8 162.9"/>',
  },
  "cloud-3": {
    box: [22, 210.5, 90.8, 243.1],
    pivot: [54, 227],
    markup:
      '<path fill="var(--home-cloud)" d="M84.9 236.4C90.8 230.5 84.9 220.9 74.5 220.1C68.6 219.4 64.2 220.9 61.2 218.7C56 211.3 39.8 210.5 31.6 220.1C27.9 224.6 23.5 227.5 22.7 232.7C22 239.4 29.4 240.9 38.3 240.9C54.6 242.3 78.2 243.1 84.9 236.4Z"/><path fill="none" stroke="var(--home-cloud-line)" stroke-width="3" stroke-linecap="round" d="M61.2 219.4C56.8 221.6 53.8 225.3 53.1 229.8"/>',
  },
  "far-1": {
    box: [32.5, 330, 191.5, 430],
    pivot: null,
    markup:
      '<path fill="var(--home-far)" d="M109 330C131.5 330 145 340 154 360C161.5 380 187 392 191.5 430L32.5 430C37 394 58 380 67 359C76 340 89.5 330 109 330Z"/>',
  },
  "far-2": {
    box: [205.9, 322, 386.1, 432],
    pivot: null,
    markup:
      '<path fill="var(--home-far)" d="M292.6 322C318.1 322 333.4 333 343.6 355C352.1 377 381 390.2 386.1 432L205.9 432C211 392.4 234.8 377 245 353.9C255.2 333 270.5 322 292.6 322Z"/>',
  },
  mid: {
    box: [262, 300, 474, 430],
    pivot: null,
    markup:
      '<path fill="var(--home-mid)" d="M364 300C394 300 412 313 424 339C434 365 468 380.6 474 430L262 430C268 383.2 296 365 308 337.7C320 313 338 300 364 300Z"/><path fill="none" stroke="var(--home-mid-line)" stroke-width="5" stroke-linecap="round" d="M352 324C348 333 343 340 336 345"/>',
  },
  near: {
    box: [-78.7, 326, 122.7, 436],
    pivot: null,
    markup:
      '<path fill="var(--home-near)" d="M18.2 326C46.7 326 63.8 337 75.2 359C84.7 381 117 394.2 122.7 436L-78.7 436C-73 396.4 -46.4 381 -35 357.9C-23.6 337 -6.5 326 18.2 326Z"/>',
  },
  "tree-1": {
    box: [44.7, 355.7, 84.2, 402.6],
    pivot: [64, 398],
    markup:
      '<path fill="var(--home-trunk)" d="M60.9 389.7L67.1 389.7L67.9 402.6L60.1 402.6Z"/><path fill="var(--home-gold)" d="M64 355.7C73.2 355.7 76 364 78.7 372.2C81.5 379.6 84.2 382.4 82.4 387.9C80.6 393.4 72.3 393.4 64 393.4C55.7 393.4 46.5 393.4 45.6 387C44.7 381.4 48.4 377.8 50.2 371.3C53 363 55.7 355.7 64 355.7Z"/><path fill="none" stroke="var(--home-gold-line)" stroke-width="2.9" stroke-linecap="round" d="M71.4 373.2C73.2 376.8 74.1 380.5 73.2 384.2"/>',
  },
  "tree-2": {
    box: [0, 350, 53.3, 413.2],
    pivot: [26, 407],
    markup:
      '<path fill="var(--home-trunk)" d="M21.8 395.8L30.2 395.8L31.2 413.2L20.8 413.2Z"/><path fill="var(--home-leaf)" d="M26 350C38.4 350 42.1 361.1 45.8 372.3C49.6 382.2 53.3 385.9 50.8 393.4C48.3 400.8 37.2 400.8 26 400.8C14.8 400.8 2.4 400.8 1.2 392.1C0 384.7 4.9 379.7 7.4 371C11.1 359.9 14.8 350 26 350Z"/><path fill="none" stroke="var(--home-leaf-line)" stroke-width="3.3" stroke-linecap="round" d="M35.9 373.5C38.4 378.5 39.6 383.4 38.4 388.4"/>',
  },
  "tree-3": {
    box: [310.3, 362.8, 340.4, 398.5],
    pivot: [325, 395],
    markup:
      '<path fill="var(--home-trunk)" d="M322.6 388.7L327.4 388.7L327.9 398.5L322.1 398.5Z"/><path fill="var(--home-leaf)" d="M325 362.8C332 362.8 334.1 369.1 336.2 375.4C338.3 381 340.4 383.1 339 387.3C337.6 391.5 331.3 391.5 325 391.5C318.7 391.5 311.7 391.5 311 386.6C310.3 382.4 313.1 379.6 314.5 374.7C316.6 368.4 318.7 362.8 325 362.8Z"/><path fill="none" stroke="var(--home-leaf-line)" stroke-width="2.5" stroke-linecap="round" d="M330.6 376.1C332 378.9 332.7 381.7 332 384.5"/>',
  },
  "tree-4": {
    box: [344.8, 350.8, 396.4, 412],
    pivot: [370, 406],
    markup:
      '<path fill="var(--home-trunk)" d="M365.9 395.2L374.1 395.2L375 412L365 412Z"/><path fill="var(--home-leaf)" d="M370 350.8C382 350.8 385.6 361.6 389.2 372.4C392.8 382 396.4 385.6 394 392.8C391.6 400 380.8 400 370 400C359.2 400 347.2 400 346 391.6C344.8 384.4 349.6 379.6 352 371.2C355.6 360.4 359.2 350.8 370 350.8Z"/><path fill="none" stroke="var(--home-leaf-line)" stroke-width="3.2" stroke-linecap="round" d="M379.6 373.6C382 378.4 383.2 383.2 382 388"/>',
  },
} as const;
