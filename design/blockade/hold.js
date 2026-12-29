// Isolated paper prototype. One apartment, three posts, no network or saves.
function createDefense() {
  const plan = [
    // Seconds, approach (0 west, 1 south), group size, spacing in seconds.
    [2, 0, 5, 1.25], [10, 1, 6, 1.1], [18, 0, 3, 1.8],
    [25, 1, 7, .95], [30, 0, 6, 1.05], [39, 0, 6, 1.1],
    [45, 1, 7, 1.0], [54, 1, 4, 1.4], [58, 0, 7, .96],
    [65, 1, 6, 1.05], [68, 0, 4, 1.3], [74, 1, 6, .94],
    [77, 0, 5, .93]
  ]
  const schedule = plan.flatMap(([at, lane, count, interval]) =>
    Array.from({length: count}, (_,i) => ({ at: at+i*interval, lane })))
    .sort((a,b) => a.at-b.at)
  const state = {
    time:0, duration:90, mode:"ready", focus:0, door:100, repairs:2,
    mobs:[], next:0, stopped:0, fire:[0,0,0], pulse:[0,0,0], lost:0
  }
  function focus(lane) {
    if (lane<0 || lane>2 || !Number.isInteger(lane) || ["won","lost"].includes(state.mode)) return
    state.focus=lane
  }
  function toggle() {
    if (state.mode==="running") state.mode="paused"
    else if (["ready","paused"].includes(state.mode)) state.mode="running"
  }
  function repair() {
    if (!["paused","running"].includes(state.mode) || !state.repairs || state.door>=100) return false
    state.door=Math.min(100,state.door+45)
    state.repairs--
    return true
  }
  function step(dt) {
    if (state.mode!=="running") return
    state.time+=dt
    while (schedule[state.next]?.at <= state.time) {
      const order=schedule[state.next++]
      state.mobs.push({lane:order.lane, pos:0, id:state.next})
    }
    for(const m of state.mobs) {
      if (m.lane===2) {
        m.pos+=dt/7
      } else {
        m.pos=Math.min(1,m.pos+dt/6)
        if (m.pos>=1 && state.door<=0) { m.lane=2; m.pos=0 }
        else if (m.pos>=1) state.door=Math.max(0,state.door-dt*6)
      }
    }
    // Progress stays with each defender. Switching orders never resets a shot.
    for (let lane=0;lane<3;lane++) {
      state.pulse[lane]=Math.max(0,state.pulse[lane]-dt)
      let target
      for(const m of state.mobs) {
        if (m.lane===lane && (!target || m.pos>target.pos)) target=m
      }
      if (!target) continue
      state.fire[lane]+=dt/(state.focus===lane?(lane===2?2.4:1.22):4.8)
      if (state.fire[lane]>=1) {
        state.fire[lane]-=1
        state.stopped++
        state.pulse[lane]=.19
        state.mobs.splice(state.mobs.indexOf(target),1)
      }
    }
    state.mobs=state.mobs.filter(m=>{
      if (m.lane!==2 || m.pos<1) return true
      state.lost++
      return false
    })
    if (state.lost>=3) state.mode="lost"
    else if (state.time>=state.duration-1e-7) {state.time=state.duration;state.mode="won"}
  }
  return {state,focus,toggle,repair,step}
}
