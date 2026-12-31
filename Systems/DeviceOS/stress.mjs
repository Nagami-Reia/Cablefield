import { course } from './load.mjs';
for (let seed = +(process.argv[3] || 1); seed <= +(process.argv[4] || 10); seed++) {
  try {
    console.log(JSON.stringify(await course(process.argv[2], seed)));
  } catch (error) {
    console.log(JSON.stringify({ seed, error: error.message }));
    process.exitCode = 1;
  }
}
