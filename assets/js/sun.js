/* Where the sun is: the light in the kitchen is the light outside. */
const RAD = Math.PI / 180;
const LATITUDE = 59; // Stockholm's: near enough for the whole country

// How high the sun stands, and how far from noon it is, in degrees.
export const sun = (now = new Date()) => {
  const jan = new Date(now.getFullYear(), 0, 1), day = (now - jan) / 864e5;
  const summertime = (jan.getTimezoneOffset() - now.getTimezoneOffset()) / 60;
  const turn = (now.getHours() + now.getMinutes() / 60 - 12 - summertime) * 15;
  const tilt = -23.44 * Math.cos(2 * Math.PI * (day + 10) / 365) * RAD;
  const high = Math.asin(
    Math.sin(LATITUDE * RAD) * Math.sin(tilt) +
      Math.cos(LATITUDE * RAD) * Math.cos(tilt) * Math.cos(turn * RAD),
  ) / RAD;
  return { high, turn };
};
// How far the evening has come: 0 by day, 1 when the sun has set.
export const evening = (high = sun().high) => 1 - Math.min(1, Math.max(0, (high + 7) / 10))
