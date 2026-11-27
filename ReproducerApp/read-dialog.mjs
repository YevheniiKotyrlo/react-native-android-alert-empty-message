// Reads a `uiautomator dump` of the dialog App.tsx raises and prints what sits between its title and its buttons.
// Exits 1 while a message view with no text is laid out there, 0 when the dialog has no message view, and 2 when the
// dump shows no such dialog or its message view holds text.
import { readFileSync } from 'node:fs';

const title = 'Discard changes?';
const [dumpPath] = process.argv.slice(2);

/** @param {string} attributes @param {string} name */
function attribute(attributes, name) {
  const match = new RegExp(`\\b${name}="([^"]*)"`).exec(attributes);
  return match ? match[1] : undefined;
}

/** @param {string} bounds */
function parseBounds(bounds) {
  const match = /^\[(\d+),(\d+)\]\[(\d+),(\d+)\]$/.exec(bounds);
  if (!match) {
    console.log(`unreadable bounds "${bounds}" in the dump`);
    process.exit(2);
  }
  const [left, top, right, bottom] = match.slice(1).map(Number);
  return { left, top, right, bottom, height: bottom - top };
}

const nodes = [...readFileSync(dumpPath, 'utf8').matchAll(/<node\b([^>]*)>/g)].map(([, attributes]) => ({
  resourceId: attribute(attributes, 'resource-id') ?? '',
  text: attribute(attributes, 'text') ?? '',
  bounds: parseBounds(attribute(attributes, 'bounds') ?? ''),
}));

const titleNode = nodes.find(node => node.text === title);
const buttons = nodes.filter(node => /^android:id\/button[123]$/.test(node.resourceId));
if (!titleNode || buttons.length === 0) {
  console.log(`no dialog titled "${title}" with buttons in the dump`);
  process.exit(2);
}
const buttonsTop = Math.min(...buttons.map(button => button.bounds.top));
console.log(`title "${title}" ends at y=${titleNode.bounds.bottom}, buttons start at y=${buttonsTop}`);
console.log(`gap between them: ${buttonsTop - titleNode.bounds.bottom} px`);

const message = nodes.find(node => node.resourceId === 'android:id/message');
if (!message) {
  console.log('no android:id/message view in the dialog');
  process.exit(0);
}
if (message.text !== '') {
  console.log(`android:id/message holds "${message.text}", which App.tsx never passes`);
  process.exit(2);
}
console.log(
  `android:id/message is laid out with no text: y=${message.bounds.top}..${message.bounds.bottom}, ${message.bounds.height} px tall`,
);
process.exit(1);
