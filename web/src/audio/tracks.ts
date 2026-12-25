/** Original files, used unmodified. Names must match `scripts/audio-plugin.js`. */
const DAVIDKBD = 'DavidKBD - InterstellarPack - ';

export const MENU_TRACK = 'future.ogg';

export const LEVEL_TRACKS = [
  `${DAVIDKBD}01 - Interstellar.ogg`,
  `${DAVIDKBD}02 - Plasma Storm.ogg`,
  '09-LANDR-09 - Action-Balanced-Medium.mp3',
  `${DAVIDKBD}08 - Synth Kobra.ogg`,
  'retro_metal.ogg',
  `${DAVIDKBD}03 - Temple of Madness.ogg`,
  '10-LANDR-10 - Lock On-Balanced-Medium.mp3',
  `${DAVIDKBD}07 - Electric Firework.ogg`,
  '16_bit_space.ogg',
  `${DAVIDKBD}04 - Horsehead Nebula.ogg`,
  '12-LANDR-12 - Search & Destroy-Balanced-Medium.mp3',
  `${DAVIDKBD}09 - Spiral of Plasma.ogg`,
  'glitch.ogg',
  `${DAVIDKBD}05 - Forgotten Station.ogg`,
  `${DAVIDKBD}06 - Hope on the Horizon.ogg`,
];

export const VOICES = {
  start: 'Go Go Go!.wav',
  clear: 'Good Job 1.wav',
  over: 'You NOOB!.wav',
} as const;

/** Some browsers cannot play OGG; the MP3 tracks then cover every level. */
export function trackFor(level: number, ogg: boolean): string {
  const usable = ogg ? LEVEL_TRACKS : LEVEL_TRACKS.filter((name) => name.endsWith('.mp3'));
  return usable[(level - 1) % usable.length]!;
}

export const menuTrack = (ogg: boolean): string => (ogg ? MENU_TRACK : trackFor(1, false));

export const audioUrl = (folder: 'music' | 'voice', name: string): string =>
  `./audio/${folder}/${encodeURIComponent(name)}`;
