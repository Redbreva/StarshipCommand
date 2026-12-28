// What the shared browser test (BBCGameKit/Web/test.mjs) needs to know about this game.
export default {
  // x is how fast the ship turns, which is 128 when it is still. The mouse only presses the buttons.
  stepRight: 1, stickRight: 1, mouse: false, stickAlone: true,
  hiRes: ['sc_hiresMode', 'b:1'],            // the setting that keeps the Hi-Res picture
  titlePages: false, numberKeys: [],
  steady: 'webGame.game.test_set(0, 0)',     // a new game
  keysSteady: true,
  saves: 'StarshipCommand', scores: 'records',
  // A good score, a ship with no energy left, and Return at the end of its report.
  goodScore: `(() => { const g = webGame.game; g.test_set(0, 0); g.test_set(1, 5000);
    for (let i = 0; i < 20000 && !g.test_state(13); i++) { g.test_set(2, 0); webGame.step(1/60); }
    for (let i = 0; i < 20 && g.test_state(4) !== 2; i++) { g.game_key(36, 1, 0); webGame.step(1/30); g.game_key(36, 0, 0); for (let k = 0; k < 30; k++) webGame.step(1/60); } })()`,
  async play({ js, key, tap, state, check, sleep, shoot }) {
    const is = n => js('webGame.game.test_state(' + n + ')');
    await js(this.steady);
    const v0 = await is(8);
    await key('ArrowDown', 'ArrowDown', true); await sleep(700); await key('ArrowDown', 'ArrowDown', false);
    check('the down arrow brakes', (await is(8)) < v0, v0 + ' to ' + (await is(8)));
    await key('Space', ' ', true); await sleep(500);
    check('Space fires', (await is(11)) > 0); await key('Space', ' ', false);
    // One frame's press each, twenty times over, as the game moves only in about half of the frames.
    const heard = await js(`(() => { const g = webGame.game; let n = 0; const tap = k => { g.game_key(k, 1, 0); webGame.step(1/60); g.game_key(k, 0, 0); webGame.step(1/60); webGame.step(1/60); };
      for (let i = 0; i < 20; i++) { g.test_set(0, 0); for (let j = 0; j < i % 4; j++) webGame.step(1/60); tap(11); if (g.test_state(10) === 1) n++; tap(9); if (g.test_state(10) === 0) n++; } return n; })()`);
    check('every quick press of B and V works', heard === 40, heard + ' of 40');
    // Turning and firing; if it is destroyed before it hits anything, another ship has a go.
    for (let ship = 0; ship < 10 && !(await is(0)); ship++) await js(`(() => { const g = webGame.game; if (!g.test_state(1)) g.test_set(0, 0); g.game_key(49, 1, 32); g.game_key(124, 1, 0); for (let i = 0; i < 36000 && !g.test_state(0) && g.test_state(1); i++) webGame.step(1/60); g.game_key(49, 0, 0); g.game_key(124, 0, 0); })()`);
    check('firing scores points', (await is(0)) > 0, JSON.stringify(await state()));
    await js(this.steady);
    await tap('KeyF', 'f'); await sleep(100);
    check('F launches the capsule', (await is(15)) === 1);
    await js('for (let i = 0; i < 20000 && !webGame.game.test_state(13); i++) webGame.step(1/60)');
    check('the escape capsule leads to the report', (await is(13)) === 1);
    await js('window.testHold = true'); await shoot('report'); await js('window.testHold = false');
    await js('webGame.game.test_set(3, 0)'); await sleep(100);
    await tap('Enter', 'Enter'); await sleep(100);
    check('Return opens the preparation page', (await is(14)) === 1);
    await js('window.testHold = true'); await shoot('preparation'); await js('window.testHold = false');
    await js(this.steady);
  },
  // Every frame of the forty minutes: turning, thrusting, firing, the shields, the capsule and the pages.
  keepGoing: `if (i % 90 === 40) { const k = [126, 125, 123, 124][Math.floor(i / 90) * 7 % 11 % 4]; for (const c of [126, 125, 123, 124]) g.game_key(c, 0, 0); g.game_key(k, 1, 0); }
    if (i % 600 === 300) press([11, 9, 8, 18, 19, 20, 21][Math.floor(i / 600) % 7]);
    if (i % 60 === 0 && g.test_state(4) === 2) { press(46); press(36); }
    if (i % 60 === 30 && (g.test_state(13) || g.test_state(14) || g.test_state(12))) press(36);
    if (i % 9000 === 8000) press(3);
    if (i % 7000 === 3500) { press(97); press(96); press(53); press(31); press(17); }
    if (i % 30000 === 29000) press(103);`,
};
