// The time of year, set once for everything outdoors by scripts/world.gd.
// See scripts/almanac.gd for what the numbers mean.

global uniform float season_leaves;
global uniform float season_autumn;
global uniform float season_fresh;
global uniform float season_green;
global uniform float season_dead;
global uniform float season_snow;
global uniform float season_wet;
// Which way the wind blows, and how hard: 1 is a fresh breeze.
global uniform vec2 season_wind;

const vec3 SNOW = vec3(0.80, 0.84, 0.90);
