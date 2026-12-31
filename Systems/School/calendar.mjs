import { requireThat as check } from '../Device/catalog.mjs';

// Day numbers belong to the simulation. Day zero is Monday.
export function schoolDay(c, day) {
  return c.extra_days.includes(day) ||
    (c.school_days.includes(day % 7) && !c.holidays.includes(day));
}

export function releaseDay(c, day, kind) {
  if (kind === 'term') return c.term_end;
  if (c.week === 'seven_days') return day + 7;
  let end = Math.min(day + 6 - day % 7, c.term_end);
  while (end > day && !schoolDay(c,end)) end--;
  return end;
}

export function calendar(state, type, p) {
  const c = state.defaults;
  switch (type) {
    case 'SchoolDayStarted':
      check(state.ended && Number.isSafeInteger(p.day) && p.day > state.day &&
        p.day >= c.term_start && p.day <= c.term_end && schoolDay(c,p.day), 'school_day');
      state.day = p.day;
      state.ended = false;
      break;
    case 'ClassStarted':
      check(!state.ended && !state.course && typeof p.course === 'string' && p.course,'course');
      state.course = p.course;
      break;
    case 'ClassEnded':
      check(state.course && state.course === p.course, 'course');
      state.course = null;
      break;
    case 'SchoolDayEnded':
      check(!state.ended,'day_ended');
      state.course = null;
      state.ended = true;
      break;
    case 'TermChanged':
      check(state.ended && Number.isSafeInteger(p.start) && p.start > c.term_end &&
        Number.isSafeInteger(p.end) && p.end >= p.start,'term');
      c.term_start = p.start;
      c.term_end = p.end;
      if (c.reset_on_term) state.counts = {};
      break;
    default: throw Error('type');
  }
}
