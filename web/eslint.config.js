import js from '@eslint/js';
import tseslint from 'typescript-eslint';

export default tseslint.config(
  { ignores: ['dist', 'release', 'node_modules'] },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  {
    files: ['scripts/**', 'electron/**'],
    languageOptions: {
      globals: {
        console: 'readonly',
        process: 'readonly',
        Buffer: 'readonly',
        URL: 'readonly',
        Response: 'readonly',
        window: 'readonly',
        ReadableStream: 'readonly',
      },
    },
  },
  {
    // The simulation must run headless: no DOM, no wall clock, no unseeded randomness.
    files: ['src/core/**', 'src/sim/**'],
    rules: {
      'no-restricted-globals': [
        'error',
        'window',
        'document',
        'performance',
        'localStorage',
        'requestAnimationFrame',
      ],
      'no-restricted-properties': [
        'error',
        { object: 'Math', property: 'random', message: 'Use Rng.' },
        { object: 'Date', property: 'now', message: 'Use the simulation tick.' },
      ],
    },
  },
);
