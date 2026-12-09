// clear-implements: find-replace#9.1
// clear-implements: find-replace#9.2
// clear-implements: find-replace#9.3
// clear-implements: find-replace#9.4
// clear-implements: find-replace#9.6
// clear-implements: find-replace#9.7
// clear-implements: find-replace#9.9
// clear-implements: find-replace#9.13
// clear-implements: find-replace#10.1
// clear-implements: find-replace#10.2
// clear-implements: find-replace#10.4
// clear-implements: find-replace#10.5
// clear-implements: find-replace#11.1
// clear-implements: find-replace#11.3
// clear-implements: find-replace#11.5
// clear-implements: find-replace#11.6
// clear-implements: find-replace#11.7
// clear-implements: find-replace#11.8
// clear-implements: find-replace#12.2
// clear-implements: html-pages#1.3
// clear-implements: html-pages#1.4
// clear-implements: html-pages#2.1
// clear-implements: html-pages#2.2
// clear-implements: html-pages#2.3
// clear-implements: html-pages#2.4
// clear-implements: html-pages#2.5
// clear-implements: html-pages#2.6
// clear-implements: html-pages#2.7
// clear-implements: html-pages#2.8
// clear-implements: html-pages#2.9
// clear-implements: html-pages#2.10
// clear-implements: html-pages#2.11
// clear-implements: html-pages#3.2
// clear-implements: html-pages#4.1
// clear-implements: html-pages#4.2
// clear-implements: html-pages#4.3
// clear-implements: html-pages#5.2
// clear-implements: html-pages#5.3
// clear-implements: html-pages#5.4
// clear-implements: html-pages#5.5
// clear-implements: html-pages#5.6
// clear-implements: html-pages#5.7
// clear-implements: linked-scrolling#6.4
// clear-implements: linked-scrolling#8.2
// clear-implements: linked-scrolling#8.3
// clear-implements: linked-scrolling#8.4
// clear-implements: local-files#3.3
// clear-implements: web-content-safety#1.3
'use strict';

// Edits an HTML document in place, in the rendered pane. Runs in its own JavaScript world, apart from the page's
// own scripts (which are off while editing). Each edit changes only the source of what was edited: everything
// else in the file, such as its indentation, comments, attribute quoting and entities, stays exactly as written.
//
// How: the source is tokenized with the position of every element. Each element in the page is matched to the
// tag it came from. Edits are tracked with a MutationObserver; the smallest element around an edit has its
// content written again, reusing the original source for every part that didn't change. Where tags overlap instead
// of nesting (`<b><p>x</b>y</p>`), the browser repairs the page so its elements no longer match the source; there,
// only the source of the text and elements that changed is replaced, found by each text node's own place in it.

(() => {
  const RAW_TEXT = new Set(['script', 'style', 'textarea', 'title', 'xmp', 'iframe', 'noembed', 'noframes', 'template']);
  // Raw text elements whose content is one text node in the page.
  const RAW_TEXT_NODE = new Set(['style', 'textarea', 'title', 'xmp']);
  const VOID = new Set(['area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'param', 'source', 'track', 'wbr', 'keygen']);
  // Elements the browser adds when the source leaves them out.
  const IMPLIED = new Set(['html', 'head', 'body', 'tbody', 'colgroup']);
  const HEAD_CONTENT = new Set(['base', 'basefont', 'bgsound', 'link', 'meta', 'noframes', 'script', 'style', 'template', 'title', 'noscript', 'html', 'head']);
  const CLOSES_P = new Set(('address article aside blockquote center details dialog dir div dl fieldset figcaption figure footer form ' +
    'h1 h2 h3 h4 h5 h6 header hgroup hr li main menu nav ol p pre section summary table ul dd dt plaintext listing search').split(' '));
  const P_SCOPE = new Set(['button', 'table', 'td', 'th', 'caption', 'html', 'template', 'object', 'applet', 'marquee']);
  const SPECIAL = new Set(('address applet area article aside base basefont bgsound blockquote body br button caption center col colgroup ' +
    'dd details dir div dl dt embed fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6 head header hgroup hr html ' +
    'iframe img input keygen li link listing main marquee menu meta nav noembed noframes noscript object ol p param plaintext pre ' +
    'script search section select source style summary table tbody td template textarea tfoot th thead title tr track ul wbr xmp').split(' '));
  const TABLE_SCOPE = new Set(['table', 'html', 'template']);
  const BLOCK = new Set(('address article aside blockquote details dialog div dl dd dt fieldset figcaption figure footer form ' +
    'h1 h2 h3 h4 h5 h6 header hgroup hr li main nav ol p pre section summary table thead tbody tfoot tr td th caption ul ' +
    'img video audio canvas iframe picture svg').split(' '));
  const END_TAG = /<\/([A-Za-z][^\s/>]*)[^>]*>?/y;
  const SCRIPT_MARK = 'data-markdown-studio-script';

  const send = (name, body) => window.webkit?.messageHandlers?.[name]?.postMessage(body);

  // -------------------------------------------------------------------------------------------------------------
  // Tokenizer: every element's start tag, content and end tag positions, nested the way a browser nests them
  // (including the end tags HTML lets you leave out, such as </p> and </li>).
  // -------------------------------------------------------------------------------------------------------------

  function tokenize(src) {
    const n = src.length;
    const roots = [];
    const all = [];
    const stack = [];
    const texts = []; // runs of text and comments between the tags, as the page's text and comment nodes come from
    let textFrom = 0;
    let strayEndTags = false;
    const addText = to => {
      if (to > textFrom) texts.push({ start: textFrom, end: to });
      textFrom = to;
    };
    const top = () => stack[stack.length - 1]?.name;
    // Ends the elements from `k` up, where something else starts at `at` (their end tags were left out).
    const closeFrom = (k, at) => {
      if (k < 0) return;
      while (stack.length > k) {
        const el = stack.pop();
        el.contentEnd = el.end = at;
      }
    };
    const find = (match, stop) => {
      for (let k = stack.length - 1; k >= 0; k--) {
        const el = stack[k];
        if (match(el.name)) return k;
        if (stop(el.name) || el.foreign) return -1;
      }
      return -1;
    };
    const closeP = at => closeFrom(find(name => name === 'p', name => P_SCOPE.has(name)), at);
    const closeListItem = (names, at) => closeFrom(find(name => names.includes(name),
      name => SPECIAL.has(name) && name !== 'address' && name !== 'div' && name !== 'p'), at);

    function closeImplicitly(name, at) {
      const head = stack.findIndex(el => el.name === 'head');
      if (head >= 0 && !HEAD_CONTENT.has(name)) closeFrom(head, at);
      if (CLOSES_P.has(name)) closeP(at);
      if (name === 'li') closeListItem(['li'], at);
      else if (name === 'dd' || name === 'dt') closeListItem(['dd', 'dt'], at);
      else if (/^h[1-6]$/.test(name) && /^h[1-6]$/.test(top() ?? '')) closeFrom(stack.length - 1, at);
      else if (name === 'tr') closeFrom(find(n => n === 'tr', n => TABLE_SCOPE.has(n) || n === 'tbody' || n === 'thead' || n === 'tfoot'), at);
      else if (name === 'td' || name === 'th') closeFrom(find(n => n === 'td' || n === 'th', n => TABLE_SCOPE.has(n) || n === 'tr'), at);
      else if (name === 'tbody' || name === 'thead' || name === 'tfoot') {
        const table = find(n => n === 'table', n => n === 'html' || n === 'template');
        if (table >= 0) closeFrom(table + 1, at);
      } else if (name === 'option' && top() === 'option') closeFrom(stack.length - 1, at);
      else if (name === 'optgroup') {
        if (top() === 'option') closeFrom(stack.length - 1, at);
        if (top() === 'optgroup') closeFrom(stack.length - 1, at);
      }
    }

    let i = 0;
    while (i < n) {
      const lt = src.indexOf('<', i);
      if (lt < 0) break;
      const next = src.charCodeAt(lt + 1);
      if (src.startsWith('<!--', lt)) {
        const e = src.indexOf('-->', lt + 4);
        i = e < 0 ? n : e + 3;
        addText(lt);
        texts.push({ start: lt, end: i, comment: src.slice(lt + 4, e < 0 ? n : e) });
        textFrom = i;
        continue;
      }
      if (src.startsWith('<![CDATA[', lt) && stack[stack.length - 1]?.foreign) {
        const e = src.indexOf(']]>', lt);
        i = e < 0 ? n : e + 3;
        addText(lt);
        textFrom = i;
        continue;
      }
      if (next === 33 || next === 63) { // <!DOCTYPE …> or <?…>
        const e = src.indexOf('>', lt + 2);
        i = e < 0 ? n : e + 1;
        addText(lt);
        textFrom = i;
        continue;
      }
      if (next === 47) { // end tag
        END_TAG.lastIndex = lt;
        const m = END_TAG.exec(src);
        if (!m) { i = lt + 1; continue; }
        const name = m[1].toLowerCase();
        const end = lt + m[0].length;
        let k = stack.length - 1;
        while (k >= 0 && stack[k].name !== name) k--;
        if (k >= 0) {
          closeFrom(k + 1, lt);
          const el = stack.pop();
          el.contentEnd = lt;
          el.end = end;
          el.explicitEnd = true;
        } else {
          strayEndTags = true;
        }
        addText(lt);
        i = textFrom = end;
        continue;
      }
      if (!((next >= 65 && next <= 90) || (next >= 97 && next <= 122))) { i = lt + 1; continue; }

      // Start tag: its name, then attributes up to the closing '>' (which may appear inside quoted values).
      let j = lt + 1;
      while (j < n && !/[\s/>]/.test(src[j])) j++;
      const name = src.slice(lt + 1, j).toLowerCase();
      let selfClosing = false;
      while (j < n) {
        const c = src[j];
        if (c === '>') { j++; break; }
        if (c === '/' && src[j + 1] === '>') { selfClosing = true; j += 2; break; }
        if (c === '=') {
          j++;
          while (j < n && /\s/.test(src[j])) j++;
          const quote = src[j];
          if (quote === '"' || quote === "'") {
            const e = src.indexOf(quote, j + 1);
            j = e < 0 ? n : e + 1;
          }
          continue;
        }
        j++;
      }
      const inForeign = !!stack[stack.length - 1]?.foreign;
      addText(lt);
      textFrom = j;
      if (!inForeign) closeImplicitly(name, lt);
      const parent = stack[stack.length - 1] ?? null;
      const el = {
        name, start: lt, contentStart: j, contentEnd: j, end: j, explicitEnd: false, parent, children: [],
        foreign: !!parent?.foreign || name === 'svg' || name === 'math',
      };
      (parent ? parent.children : roots).push(el);
      all.push(el);
      i = j;
      if (el.foreign ? selfClosing : VOID.has(name)) continue;
      if (!el.foreign && RAW_TEXT.has(name)) {
        const close = new RegExp(`</${name}[\\s/>]`, 'ig');
        close.lastIndex = j;
        const m = close.exec(src);
        if (!m) {
          el.contentEnd = el.end = n;
          i = n;
        } else {
          const gt = src.indexOf('>', m.index);
          el.contentEnd = m.index;
          el.end = i = gt < 0 ? n : gt + 1;
          el.explicitEnd = true;
        }
        // Scripts are left out of the page, and templates and frames keep their content elsewhere.
        if (RAW_TEXT_NODE.has(name)) texts.push({ start: j, end: el.contentEnd, raw: name !== 'title' && name !== 'textarea' });
        textFrom = i;
        continue;
      }
      if (!el.foreign && name === 'plaintext') {
        el.contentEnd = el.end = i = n;
        texts.push({ start: j, end: n, raw: true });
        textFrom = n;
        continue;
      }
      stack.push(el);
    }
    closeFrom(0, n);
    addText(n);
    return { roots, all, texts, strayEndTags };
  }

  // -------------------------------------------------------------------------------------------------------------
  // Matching the page's elements to the source
  // -------------------------------------------------------------------------------------------------------------

  let source = null;
  let tokOf = new WeakMap(); // element → its token
  let safe = new WeakSet(); // elements (and the document) whose children match the source exactly
  let kidsAtMap = new WeakMap(); // element → its children when matched
  let attrsAtMap = new WeakMap();
  let dirty = new WeakSet(); // nodes changed since, and everything around them
  let rootToken = null;
  let lineStarts = [0];
  let anchors = []; // block elements with their source lines, for linked scrolling
  let anchorCache = null;
  let misnested = false; // the page's elements don't match its tags everywhere (tags overlap, or end tags are stray)
  let rangeOf = new WeakMap(); // text and comment node → where it is in the source
  let clean = new WeakSet(); // elements whose source, start tag to end, holds exactly what they hold on the page

  const isElement = node => node?.nodeType === Node.ELEMENT_NODE;
  const isImplied = node => isElement(node) && !tokOf.has(node) && IMPLIED.has(node.localName);
  const attributesText = el => [...el.attributes].map(a => `${a.name}=${a.value}`).join('\u0000');

  // An element's children, with any elements the browser added in between (such as <tbody>) looked through.
  function effectiveChildren(node) {
    const kids = [];
    for (const child of node.childNodes) {
      if (isImplied(child)) kids.push(...effectiveChildren(child));
      else kids.push(child);
    }
    return kids;
  }

  function lineAt(offset) {
    let low = 0;
    let high = lineStarts.length - 1;
    while (low < high) {
      const mid = (low + high + 1) >> 1;
      if (lineStarts[mid] <= offset) low = mid; else high = mid - 1;
    }
    return low;
  }

  function map(src) {
    source = src;
    lineStarts = [0];
    for (let k = src.indexOf('\n'); k >= 0; k = src.indexOf('\n', k + 1)) lineStarts.push(k + 1);
    const { roots, all, texts, strayEndTags } = tokenize(src);
    tokOf = new WeakMap();
    safe = new WeakSet();
    kidsAtMap = new WeakMap();
    attrsAtMap = new WeakMap();
    dirty = new WeakSet();
    rangeOf = new WeakMap();
    clean = new WeakSet();
    misnested = strayEndTags;
    rootToken = { children: roots, contentStart: 0, contentEnd: src.length, start: 0, end: src.length };

    // Elements appear in the same order as their start tags, apart from those the browser adds or moves.
    let t = 0;
    const walker = document.createTreeWalker(document, NodeFilter.SHOW_ELEMENT);
    const mapped = [];
    for (let el = walker.nextNode(); el; el = walker.nextNode()) {
      const name = el.localName === 'template' && el.hasAttribute(SCRIPT_MARK) ? 'script' : el.localName.toLowerCase();
      if (t >= all.length) continue;
      let k = t;
      const limit = IMPLIED.has(name) ? t + 1 : Math.min(all.length, t + 4);
      while (k < limit && all[k].name !== name) k++;
      if (k < limit && k < all.length) {
        tokOf.set(el, all[k]);
        mapped.push(el);
        t = k + 1;
      } else if (!IMPLIED.has(name)) {
        misnested = true; // an element the browser made, such as the copy of a <b> it closed and opened again
      }
    }

    const check = (node, token) => {
      const kids = effectiveChildren(node);
      kidsAtMap.set(node, kids);
      let m = 0;
      for (const kid of kids) {
        if (!isElement(kid)) continue;
        if (tokOf.get(kid) !== token.children[m]) return;
        m++;
      }
      if (m === token.children.length) safe.add(node);
    };
    check(document, rootToken);
    for (const el of mapped) {
      check(el, tokOf.get(el));
      attrsAtMap.set(el, attributesText(el));
    }
    if (misnested) mapMisnested(texts);

    anchors = mapped
      .filter(el => BLOCK.has(el.localName) && document.body?.contains(el))
      .map(el => ({ el, line: lineAt(tokOf.get(el).start) }));
    anchorCache = null;
  }

  // -------------------------------------------------------------------------------------------------------------
  // Writing edited content back as source
  // -------------------------------------------------------------------------------------------------------------

  const escapeText = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/ /g, '&nbsp;');
  const escapeAttribute = s => s.replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/ /g, '&nbsp;');
  const isBlock = node => isElement(node) && BLOCK.has(node.localName);

  function indentAt(offset) {
    const start = lineStarts[lineAt(offset)];
    return source.slice(start, offset).match(/^[ \t]*/)[0];
  }

  function startTag(el) {
    const token = tokOf.get(el);
    if (token && attrsAtMap.get(el) === attributesText(el)) return source.slice(token.start, token.contentStart);
    const attributes = [...el.attributes].map(a => (a.value === '' ? ` ${a.name}` : ` ${a.name}="${escapeAttribute(a.value)}"`));
    return `<${el.localName}${attributes.join('')}>`;
  }

  function serialize(node) {
    switch (node.nodeType) {
      case Node.TEXT_NODE: {
        const parent = node.parentNode?.localName;
        return parent && RAW_TEXT.has(parent) && parent !== 'textarea' && parent !== 'title' ? node.data : escapeText(node.data);
      }
      case Node.COMMENT_NODE: return `<!--${node.data}-->`;
      case Node.DOCUMENT_TYPE_NODE: return `<!DOCTYPE ${node.name}>`;
      case Node.ELEMENT_NODE: break;
      default: return '';
    }
    if (isImplied(node)) return effectiveChildren(node).map(serialize).join('');
    const token = tokOf.get(node);
    if (token && !dirty.has(node)) return source.slice(token.start, token.end);
    const open = startTag(node);
    if (VOID.has(node.localName)) return open;
    const inner = token && safe.has(node) ? content(node, token) : [...node.childNodes].map(serialize).join('');
    const close = token ? source.slice(token.contentEnd, token.end) : `</${node.localName}>`;
    return open + inner + close;
  }

  // The source of each text and comment node that lay between two children, when that stretch of source holds
  // just those nodes (text and comments, in the same order), so unchanged ones can be written as they were.
  function gapSources(nodes, text) {
    const pieces = text.split(/(<!--[\s\S]*?-->)/).filter(piece => piece !== '');
    const sources = new Map();
    if (pieces.length !== nodes.length) return sources;
    for (let k = 0; k < nodes.length; k++) {
      const isComment = pieces[k].startsWith('<!--');
      if (isComment ? nodes[k].nodeType !== Node.COMMENT_NODE : nodes[k].nodeType !== Node.TEXT_NODE || pieces[k].includes('<')) {
        return new Map();
      }
      sources.set(nodes[k], pieces[k]);
    }
    return sources;
  }

  // An element's content (or the whole document's), reusing the source of its unchanged children and of the
  // unchanged text, comments and spacing between them.
  function content(node, token) {
    const kids = effectiveChildren(node);
    const before = kidsAtMap.get(node) ?? [];
    let out = '';
    let lastWasBlock = false;
    let previous = null; // the last child written from its place in the source
    let gap = [];

    const writeGap = following => {
      const from = previous ? tokOf.get(previous).end : token.contentStart;
      const to = following ? tokOf.get(following).start : token.contentEnd;
      const a = previous ? before.indexOf(previous) : -1;
      const b = following ? before.indexOf(following) : before.length;
      const known = (!previous || a >= 0) && (!following || b >= 0);
      const unchanged = known && b - a - 1 === gap.length && from <= to
        && gap.every((n, k) => n === before[a + 1 + k] && !dirty.has(n));
      if (unchanged) {
        out += source.slice(from, to);
        if (gap.length || from < to) lastWasBlock = false;
      } else {
        const sourceOf = known && from <= to ? gapSources(before.slice(a + 1, b), source.slice(from, to)) : new Map();
        // Where something was removed, its surrounding line breaks would leave a blank line: keep only the last.
        const blank = n => n?.nodeType === Node.TEXT_NODE && /^\s*$/.test(n.data) && n.data.includes('\n');
        const nodes = gap.filter((n, k) => !(blank(n) && blank(gap[k + 1])));
        // New blocks go on their own line, indented like the block before them.
        for (const n of nodes) {
          if (isBlock(n) && lastWasBlock) out += '\n' + indentAt(previous ? tokOf.get(previous).start : token.start);
          out += sourceOf.has(n) && !dirty.has(n) ? sourceOf.get(n) : serialize(n);
          lastWasBlock = isBlock(n);
        }
      }
      if (following && isBlock(following) && lastWasBlock) out += '\n' + indentAt(tokOf.get(following).start);
      gap = [];
    };

    let position = token.contentStart;
    for (const kid of kids) {
      const kidToken = isElement(kid) ? tokOf.get(kid) : null;
      if (kidToken && (token === rootToken ? !kidToken.parent : kidToken.parent === token) && kidToken.start >= position) {
        writeGap(kid);
        out += serialize(kid);
        lastWasBlock = isBlock(kid);
        previous = kid;
        position = kidToken.end;
      } else {
        gap.push(kid);
      }
    }
    writeGap(null);
    return out;
  }

  // -------------------------------------------------------------------------------------------------------------
  // Pages with misnested tags: the browser closes, reopens or copies elements to repair overlapping tags, so its
  // elements no longer match the source's. Each text and comment node is matched to the run of source it came from
  // instead, and an edit replaces only the source of the nodes that changed (html-pages#2.10).
  // -------------------------------------------------------------------------------------------------------------

  const decoder = document.createElement('textarea');

  // The text a run of source makes, with its entities and line endings as the browser reads them.
  function runText(run) {
    if (run.text === undefined) {
      const text = source.slice(run.start, run.end);
      if (run.raw || !/[&\r]/.test(text)) {
        run.text = text.replace(/\r\n?/g, '\n');
      } else {
        decoder.innerHTML = text;
        run.text = decoder.value;
      }
    }
    return run.text;
  }

  function matchRun(node, run) {
    if (node.nodeType === Node.COMMENT_NODE) return run.comment === node.data ? { start: run.start, end: run.end } : null;
    if (run.comment !== undefined) return null;
    const text = runText(run);
    if (text === node.data) return { start: run.start, end: run.end };
    // The line break straight after <pre> or <textarea> isn't part of the page.
    if (text.startsWith('\n') && text.slice(1) === node.data && source[run.start] === '\n') return { start: run.start + 1, end: run.end };
    return null;
  }

  function mapMisnested(texts) {
    // Text and comments appear in the same order as in the source, apart from runs the browser drops or joins.
    let r = 0;
    const walker = document.createTreeWalker(document, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_COMMENT);
    for (let node = walker.nextNode(); node; node = walker.nextNode()) {
      for (let k = r; k < Math.min(texts.length, r + 16); k++) {
        const range = matchRun(node, texts[k]);
        if (range) {
          rangeOf.set(node, range);
          r = k + 1;
          break;
        }
      }
    }
    // An element is clean when its children match its tag's and each is clean or its text lies within it.
    const isClean = el => {
      const token = tokOf.get(el);
      if (!token || !safe.has(el)) return false;
      return effectiveChildren(el).every(kid => {
        if (isElement(kid)) return clean.has(kid);
        const range = rangeOf.get(kid);
        return range ? range.start >= token.contentStart && range.end <= token.contentEnd : !kid.data;
      });
    };
    const elements = [];
    const all = document.createTreeWalker(document, NodeFilter.SHOW_ELEMENT);
    for (let el = all.nextNode(); el; el = all.nextNode()) {
      elements.push(el);
      if (!kidsAtMap.has(el)) kidsAtMap.set(el, effectiveChildren(el));
    }
    for (const el of elements.reverse()) if (isClean(el)) clean.add(el);
  }

  // Where a node's source was when the page was last matched to it, if it can be written back from there.
  function sourceRange(node) {
    if (isElement(node)) {
      const token = tokOf.get(node);
      return token && clean.has(node) ? { start: token.start, end: token.end } : null;
    }
    return rangeOf.get(node) ?? null;
  }

  // A node's source, reusing what was written for it and for each part of it that didn't change.
  function sourceOf(node) {
    const range = sourceRange(node);
    if (range && !dirty.has(node)) return source.slice(range.start, range.end);
    if (!isElement(node)) return serialize(node);
    if (isImplied(node)) return effectiveChildren(node).map(sourceOf).join('');
    const open = startTag(node);
    if (VOID.has(node.localName)) return open;
    return open + [...node.childNodes].map(sourceOf).join('') + `</${node.localName}>`;
  }

  // The source to replace for the changes to one element's (or the document's) children: from the first to the last
  // child that changed, written again from the children now in their place.
  function childrenEdit(parent) {
    // WebKit removes white space it finds insignificant next to typed text; its source stays.
    const blank = node => node.nodeType === Node.TEXT_NODE && /^[ \t\n\r\f]*$/.test(node.data);
    const before = kidsAtMap.get(parent)?.filter(node => !(blank(node) && node.parentNode !== parent));
    if (!before) return null;
    const after = effectiveChildren(parent);
    const same = (a, b) => a === b && (isElement(a) || !dirty.has(a));
    let p = 0;
    while (p < before.length && p < after.length && same(before[p], after[p])) p++;
    let s = 0;
    while (s < before.length - p && s < after.length - p && same(before[before.length - 1 - s], after[after.length - 1 - s])) s++;
    const removed = before.slice(p, before.length - s);
    const added = after.slice(p, after.length - s);
    if (!removed.length && !added.length) return { from: 0, to: 0, text: '', added, none: true };

    let from;
    let to;
    let text = '';
    if (removed.length) {
      const ranges = removed.map(sourceRange);
      if (ranges.some((range, k) => !range || (k > 0 && range.start < ranges[k - 1].end))) return null;
      from = ranges[0].start;
      to = ranges[ranges.length - 1].end;
    } else {
      // Only added: after the child before them, or before the one after them.
      const previous = p > 0 ? before[p - 1] : null;
      const following = s > 0 ? before[before.length - s] : null;
      const at = (previous && sourceRange(previous)) ?? null;
      const next = !at && following ? sourceRange(following) : null;
      if (!at && !next) return null;
      from = to = at ? at.end : next.start;
      // New blocks go on their own line, indented like the block before them.
      let lastWasBlock = !!at && isBlock(previous);
      const indent = indentAt(at ? at.start : next.start);
      for (const node of added) {
        if (isBlock(node) && lastWasBlock) text += '\n' + indent;
        text += sourceOf(node);
        lastWasBlock = isBlock(node);
      }
      if (next && lastWasBlock && isBlock(following)) text += '\n' + indent;
      return { from, to, text, added };
    }
    text = added.map(sourceOf).join('');
    return { from, to, text, added };
  }

  // The new source after `records`, changing only what they changed, or null when that can't be found exactly.
  function misnestedResult(records) {
    const parents = new Set();
    const tags = new Set();
    for (const record of records) {
      if (record.type === 'characterData') parents.add(record.target.parentNode);
      else if (record.type === 'childList') parents.add(record.target);
      else if (clean.has(record.target)) tags.add(record.target);
      else if (kidsAtMap.has(record.target)) return null; // a tag the page doesn't match closely enough
    }
    const edits = [];
    const written = new Set();
    const unknown = [];
    for (const parent of parents) {
      if (!parent || !(parent === document || parent.isConnected)) continue;
      if (!kidsAtMap.has(parent)) { unknown.push(parent); continue; }
      const edit = childrenEdit(parent);
      if (!edit) return null;
      edit.parent = parent;
      for (const node of edit.added) written.add(node);
      if (!edit.none) edits.push(edit);
    }
    for (const el of tags) {
      if (!el.isConnected) continue;
      const token = tokOf.get(el);
      edits.push({ from: token.start, to: token.contentStart, text: startTag(el), parent: el });
    }
    // Changes inside nodes written again are already in their source.
    const inWritten = node => {
      for (let n = node; n; n = n.parentNode) if (written.has(n)) return true;
      return false;
    };
    if (unknown.some(parent => !inWritten(parent))) return null;
    const kept = edits.filter(edit => !inWritten(edit.parent)).sort((a, b) => b.from - a.from || b.to - a.to);
    let result = source;
    let limit = Infinity;
    for (const { from, to, text } of kept) {
      if (to > limit) return null;
      result = result.slice(0, from) + text + result.slice(to);
      limit = from;
    }
    return showsPageText(result) ? result : null;
  }

  // Whether `src` shows the page's text as it is now, checking the source found for the changes. (Not its elements
  // or white space: how the browser repairs overlapping tags depends on the text around them, white space WebKit
  // drops stays in the source, and new blocks get line breaks.)
  function showsPageText(src) {
    const parsed = new DOMParser().parseFromString(withoutScripts(src), 'text/html');
    const text = node => (node?.textContent ?? '').replace(/[ \t\n\r\f]+/g, '');
    return text(parsed.head) === text(document.head) && text(parsed.body) === text(document.body);
  }

  // -------------------------------------------------------------------------------------------------------------
  // Tracking edits and sending the new source to the app
  // -------------------------------------------------------------------------------------------------------------

  let pending = []; // changes not yet written to the source
  const observer = new MutationObserver(records => {
    pending.push(...records);
    scheduleSync();
  });
  const takeChanges = () => {
    const records = pending.concat(observer.takeRecords());
    pending = [];
    return records;
  };
  let syncTimer = null;

  function scheduleSync() {
    clearTimeout(syncTimer);
    syncTimer = setTimeout(sync, 120);
  }

  function markDirty(node) {
    for (let n = node; n; n = n.parentNode) dirty.add(n);
  }

  // The nearest element around `node` whose content can be written again (or the document).
  function editRoot(node) {
    for (let n = node; n; n = n.parentNode) {
      if (n === document) return safe.has(document) ? document : null;
      if (tokOf.has(n) && safe.has(n)) return n;
    }
    return null;
  }

  function sync() {
    clearTimeout(syncTimer);
    syncTimer = null;
    const records = takeChanges();
    if (!records.length || source === null) return;
    const starts = [];
    for (const record of records) {
      if (record.type === 'characterData') {
        markDirty(record.target);
        starts.push(record.target.parentNode);
      } else {
        markDirty(record.target);
        starts.push(record.type === 'attributes' ? record.target.parentNode : record.target);
      }
    }

    const repaired = misnested ? misnestedResult(records) : null;
    if (repaired !== null) {
      if (repaired === source) return;
      map(repaired);
      send('markdown', repaired);
      return;
    }

    let roots = [];
    let whole = false;
    for (const start of starts) {
      if (!start?.isConnected && start !== document) continue;
      const root = editRoot(start);
      if (!root) { whole = true; break; }
      if (root === document) { roots = [document]; break; }
      roots.push(root);
    }

    let result;
    if (whole) {
      // The page's structure doesn't match its source closely enough here to edit just a part of it.
      const doctype = document.doctype ? serialize(document.doctype) + '\n' : '';
      result = doctype + serialize(document.documentElement);
    } else if (roots[0] === document) {
      result = content(document, rootToken);
    } else {
      roots = [...new Set(roots)].filter(r => !roots.some(other => other !== r && other.contains(r)));
      const edits = roots.map(r => ({ token: tokOf.get(r), text: content(r, tokOf.get(r)) }))
        .sort((a, b) => b.token.contentStart - a.token.contentStart);
      result = source;
      for (const { token, text } of edits) {
        result = result.slice(0, token.contentStart) + text + result.slice(token.contentEnd);
      }
    }
    if (result === source) return;
    map(result);
    send('markdown', result);
  }

  // Changes the page makes to itself (such as reloading images) aren't edits.
  function quietly(change) {
    sync();
    change();
    takeChanges();
  }

  // -------------------------------------------------------------------------------------------------------------
  // Called from Swift
  // -------------------------------------------------------------------------------------------------------------

  let isEditable = true;

  function setEditable(editable) {
    isEditable = editable;
    document.designMode = editable ? 'on' : 'off';
    if (editable) document.execCommand('defaultParagraphSeparator', false, 'p');
    observer.disconnect();
    if (editable) observer.observe(document, { subtree: true, childList: true, characterData: true, attributes: true });
  }

  // With scripts off, WebKit leaves <script> elements out of the page altogether. Each one is shown as an empty
  // <template> instead, which is inert and allowed anywhere, so the page still matches the source element for
  // element; its script is always written back exactly as it was.
  function withoutScripts(src) {
    let out = '';
    let at = 0;
    for (const token of tokenize(src).all) {
      if (token.name !== 'script' || token.foreign || token.start < at) continue;
      out += src.slice(at, token.start) + `<template ${SCRIPT_MARK}></template>`;
      at = token.end;
    }
    return out + src.slice(at);
  }

  // Shows `src`, keeping the scroll position.
  function render(src) {
    clearTimeout(syncTimer);
    takeChanges();
    const scrollY = window.scrollY;
    const parsed = new DOMParser().parseFromString(withoutScripts(src), 'text/html');
    if (parsed.head.innerHTML !== document.head.innerHTML) document.head.replaceWith(document.adoptNode(parsed.head));
    const html = document.documentElement;
    for (const a of [...html.attributes]) if (!parsed.documentElement.hasAttribute(a.name)) html.removeAttribute(a.name);
    for (const a of parsed.documentElement.attributes) html.setAttribute(a.name, a.value);
    if (parsed.body) document.body.replaceWith(document.adoptNode(parsed.body));
    takeChanges();
    map(src);
    ignoreScrollUntil = performance.now() + 150;
    window.scrollTo(0, scrollY);
    refreshFind();
  }

  // The page was loaded from `src`. While its scripts run, it's left as they made it, for viewing only.
  window.adoptSource = (src, editable) => {
    installStyles();
    if (editable) render(src);
    else { takeChanges(); map(src); }
    setEditable(editable);
  };

  // The source was changed in the HTML pane.
  window.setSource = src => {
    if (src !== source) render(src);
  };

  // Loads images and stylesheets again, for example after access to their folder has been allowed.
  window.reloadImages = () => quietly(() => {
    for (const image of document.querySelectorAll('img[src]')) image.replaceWith(image.cloneNode(true));
    for (const link of document.querySelectorAll('link[rel~="stylesheet"][href]')) link.replaceWith(link.cloneNode(true));
  });

  // Find highlights, without adding anything to the page's markup.
  function installStyles() {
    if (window.markdownStudioStyles) return;
    try {
      const sheet = new CSSStyleSheet();
      sheet.replaceSync('::highlight(find) { background-color: rgba(255, 200, 0, 0.35); } '
        + '::highlight(find-current) { background-color: #FFC800; color: #1F2328; }');
      document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
      window.markdownStudioStyles = sheet;
    } catch {}
  }

  // -------------------------------------------------------------------------------------------------------------
  // Formatting state and commands, for the toolbar and Format menu
  // -------------------------------------------------------------------------------------------------------------

  let savedRange = null;
  let lastState = '';

  const closestIn = (node, selector) => {
    const el = isElement(node) ? node : node?.parentElement;
    const match = el?.closest(selector);
    return match && document.body?.contains(match) ? match : null;
  };
  const anchorNode = () => window.getSelection()?.anchorNode ?? null;
  const escapeHTML = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

  function postState() {
    const anchor = anchorNode();
    const inPage = !!anchor && !!document.body?.contains(anchor);
    const find = selector => (inPage ? closestIn(anchor, selector) : null);
    const heading = find('h1, h2, h3, h4, h5, h6');
    const block = find('h1, h2, h3, h4, h5, h6, pre');
    const list = find('ul, ol');
    const query = command => inPage && document.queryCommandState(command);
    const state = {
      focused: isEditable && document.hasFocus() && inPage,
      bold: heading ? !!find('strong, b') : query('bold'),
      italic: query('italic'),
      strikethrough: !!find('del, s, strike') || query('strikeThrough'),
      code: !!find('code') && !find('pre'),
      block: block ? block.localName : 'p',
      quote: !!find('blockquote'),
      list: list ? (list.localName === 'ol' ? 'ordered' : 'bullet') : '',
      marker: list ? (list.localName === 'ol' ? '.' : '-') : '',
      task: false,
      link: find('a')?.getAttribute('href') ?? null,
      outline: 0,
    };
    const json = JSON.stringify(state);
    if (json === lastState) return;
    lastState = json;
    send('state', json);
  }

  document.addEventListener('selectionchange', () => {
    const selection = window.getSelection();
    if (selection?.rangeCount && document.body?.contains(selection.getRangeAt(0).commonAncestorContainer)) {
      savedRange = selection.getRangeAt(0).cloneRange();
    }
    postState();
  });
  window.addEventListener('focus', postState);
  window.addEventListener('blur', postState);

  function restoreSelection() {
    if (document.hasFocus() && window.getSelection()?.rangeCount) return;
    window.focus();
    if (savedRange && document.body?.contains(savedRange.commonAncestorContainer)) {
      const selection = window.getSelection();
      selection.removeAllRanges();
      selection.addRange(savedRange);
    }
  }

  function toggleInlineCode() {
    const selection = window.getSelection();
    const code = closestIn(selection.anchorNode, 'code');
    if (code && !closestIn(code, 'pre')) {
      // Re-inserting the text would keep the code's monospace style, so remove the formatting instead.
      const range = document.createRange();
      range.selectNodeContents(code);
      selection.removeAllRanges();
      selection.addRange(range);
      document.execCommand('removeFormat');
    } else if (selection.isCollapsed) {
      // WebKit drops a <code> inserted at an insertion point, so insert the placeholder first, then wrap it.
      document.execCommand('insertText', false, 'code');
      const range = document.createRange();
      range.setStart(selection.anchorNode, selection.anchorOffset - 'code'.length);
      range.setEnd(selection.anchorNode, selection.anchorOffset);
      selection.removeAllRanges();
      selection.addRange(range);
      document.execCommand('insertHTML', false, '<code>code</code>');
    } else {
      document.execCommand('insertHTML', false, `<code>${escapeHTML(selection.toString())}</code>`);
    }
  }

  function setBlock(tag) {
    const current = closestIn(anchorNode(), 'h1, h2, h3, h4, h5, h6, pre');
    const target = current && current.localName === tag ? 'p' : tag;
    document.execCommand('formatBlock', false, `<${target}>`);
  }

  function toggleQuote() {
    if (closestIn(anchorNode(), 'blockquote')) {
      document.execCommand('outdent');
      return;
    }
    const item = closestIn(anchorNode(), 'li');
    if (!item) {
      document.execCommand('formatBlock', false, '<blockquote>');
      return;
    }
    // In a list, quote the item's content: formatBlock would quote the whole list.
    const selection = window.getSelection();
    const { anchorNode: a, anchorOffset, focusNode, focusOffset } = selection;
    const quote = document.createElement('blockquote');
    quote.append(...item.childNodes);
    item.append(quote);
    if (a && focusNode) selection.setBaseAndExtent(a, anchorOffset, focusNode, focusOffset);
  }

  function setList(style) {
    const list = closestIn(anchorNode(), 'ul, ol');
    if (style === 'task') return;
    if (style === 'none') {
      if (list) document.execCommand(list.localName === 'ol' ? 'insertOrderedList' : 'insertUnorderedList');
      return;
    }
    const ordered = style === 'ordered';
    if (!list || (list.localName === 'ol') !== ordered) document.execCommand(ordered ? 'insertOrderedList' : 'insertUnorderedList');
    // WebKit can put the new list inside the paragraph it came from, which isn't valid HTML.
    for (const inner of document.body.querySelectorAll('p > ul, p > ol')) {
      const p = inner.parentElement;
      if ([...p.childNodes].every(n => n === inner || (n.nodeType === Node.TEXT_NODE && !n.data.trim()))) p.replaceWith(inner);
      else p.after(inner);
    }
  }

  function setLink(url) {
    const selection = window.getSelection();
    const existing = closestIn(selection.anchorNode, 'a');
    if (existing && selection.isCollapsed) {
      const range = document.createRange();
      range.selectNodeContents(existing);
      selection.removeAllRanges();
      selection.addRange(range);
    }
    if (!url) document.execCommand('unlink');
    else if (selection.isCollapsed) document.execCommand('insertHTML', false, `<a href="${escapeHTML(url)}">${escapeHTML(url)}</a>`);
    else document.execCommand('createLink', false, url);
  }

  const COMMANDS = {
    bold: () => document.execCommand('bold'),
    italic: () => document.execCommand('italic'),
    strikethrough: () => document.execCommand('strikeThrough'),
    code: toggleInlineCode,
    block: setBlock,
    quote: toggleQuote,
    list: setList,
    link: setLink,
    rule: () => document.execCommand('insertHorizontalRule'),
    clear: () => {
      document.execCommand('removeFormat');
      document.execCommand('formatBlock', false, '<p>');
    },
  };

  window.editorCommand = (name, value) => {
    if (!isEditable || !COMMANDS[name]) return;
    restoreSelection();
    COMMANDS[name](value);
    postState();
  };

  // A key pressed with ⌘ (Save, Close, Quit…) reaches the page before the app's menus act on it, so an edit still
  // waiting is written first and the document has it.
  document.addEventListener('keydown', event => {
    if (event.metaKey && isEditable) sync();
  }, true);

  document.addEventListener('keydown', event => {
    if (!isEditable) return;
    const anchor = anchorNode();
    if (event.key === 'Enter' && !event.metaKey && closestIn(anchor, 'pre')) {
      event.preventDefault();
      document.execCommand('insertText', false, '\n');
    } else if (event.key === 'Tab' && !event.metaKey) {
      if (closestIn(anchor, 'li')) {
        event.preventDefault();
        document.execCommand(event.shiftKey ? 'outdent' : 'indent');
      } else if (closestIn(anchor, 'pre')) {
        event.preventDefault();
        document.execCommand('insertText', false, '    ');
      }
    }
  }, true);

  // ⌘-click opens a link while editing (a plain click just places the caret).
  document.addEventListener('click', event => {
    const link = closestIn(event.target, 'a[href]');
    if (!link || !isEditable) return;
    event.preventDefault();
    if (event.metaKey) send('openLink', link.href);
  }, true);

  // Paste as plain text, so text copied from other apps doesn't bring their styling into the page's source.
  document.addEventListener('paste', event => {
    if (!isEditable || !event.clipboardData) return;
    event.preventDefault();
    document.execCommand('insertText', false, event.clipboardData.getData('text/plain'));
  }, true);

  // -------------------------------------------------------------------------------------------------------------
  // Find & replace in the page's text
  // -------------------------------------------------------------------------------------------------------------

  const BLOCK_BREAKS = new Set(['P', 'DIV', 'LI', 'H1', 'H2', 'H3', 'H4', 'H5', 'H6', 'PRE', 'BLOCKQUOTE', 'TD', 'TH', 'TR',
    'TABLE', 'UL', 'OL', 'HR', 'BR', 'DT', 'DD', 'FIGCAPTION', 'SUMMARY', 'SECTION', 'ARTICLE', 'HEADER', 'FOOTER', 'NAV', 'MAIN']);
  const HIDDEN_TEXT = new Set(['SCRIPT', 'STYLE', 'TEMPLATE', 'NOSCRIPT']);
  const WORD_CHAR = '[\\p{L}\\p{N}_]';
  let findState = null;
  let findRefreshTimer = null;

  function buildRegExp(search) {
    let pattern = search.isRegex ? search.query : search.query.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    if (search.mode === 'startsWith' || search.mode === 'wholeWord') pattern = `(?<!${WORD_CHAR})(?:${pattern})`;
    if (search.mode === 'endsWith' || search.mode === 'wholeWord') pattern = `(?:${pattern})(?!${WORD_CHAR})`;
    // 'm': ^ and $ are line anchors, at every "\n" (including those between blocks).
    return new RegExp(pattern, 'gmu' + (search.matchCase ? '' : 'i'));
  }

  function textIndex() {
    const segments = [];
    let text = '';
    if (!document.body) return { text, segments };
    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT, {
      acceptNode: node => (isElement(node) && HIDDEN_TEXT.has(node.tagName) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT),
    });
    for (let node = walker.nextNode(); node; node = walker.nextNode()) {
      if (isElement(node)) {
        if (BLOCK_BREAKS.has(node.tagName) && text && !text.endsWith('\n')) text += '\n';
        continue;
      }
      segments.push({ node, start: text.length });
      text += node.nodeValue;
    }
    return { text, segments };
  }

  function positionAt(segments, offset, isEnd) {
    let low = 0;
    let high = segments.length - 1;
    while (low < high) {
      const mid = (low + high + 1) >> 1;
      const start = segments[mid].start;
      if (start < offset || (!isEnd && start === offset)) low = mid; else high = mid - 1;
    }
    const segment = segments[low];
    return [segment.node, Math.min(offset - segment.start, segment.node.nodeValue.length)];
  }

  function runFind(search, preferredIndex) {
    const regex = buildRegExp(search);
    const { text, segments } = textIndex();
    const matches = [];
    for (const match of text.matchAll(regex)) {
      if (!match[0].length) continue;
      const range = document.createRange();
      range.setStart(...positionAt(segments, match.index, false));
      range.setEnd(...positionAt(segments, match.index + match[0].length, true));
      matches.push({ range, groups: [...match] });
    }
    let current = -1;
    if (matches.length) {
      if (preferredIndex != null && preferredIndex >= 0) {
        current = Math.min(preferredIndex, matches.length - 1);
      } else {
        current = savedRange ? matches.findIndex(m => m.range.compareBoundaryPoints(Range.START_TO_START, savedRange) >= 0) : 0;
        if (current < 0) current = 0;
      }
    }
    findState = { search, matches, current };
    highlightFind();
  }

  function highlightFind() {
    if (!window.CSS?.highlights) return;
    CSS.highlights.delete('find');
    CSS.highlights.delete('find-current');
    if (!findState?.matches.length) return;
    const all = new Highlight(...findState.matches.map(m => m.range));
    all.priority = 1;
    CSS.highlights.set('find', all);
    const current = findState.matches[findState.current];
    if (current) {
      const highlight = new Highlight(current.range);
      highlight.priority = 2;
      CSS.highlights.set('find-current', highlight);
    }
  }

  function revealCurrentMatch() {
    const match = findState?.matches[findState.current];
    if (!match) return;
    const rect = match.range.getBoundingClientRect();
    if (rect.top < 40 || rect.bottom > window.innerHeight - 40) {
      window.scrollTo({ top: window.scrollY + rect.top - window.innerHeight / 3 });
    }
  }

  const findResult = (extra = {}) =>
    JSON.stringify({ count: findState?.matches.length ?? 0, current: findState?.current ?? -1, ...extra });

  window.findSearch = search => {
    if (!search || !search.query) {
      findState = null;
      highlightFind();
      return findResult();
    }
    try {
      runFind(search);
    } catch (error) {
      findState = null;
      highlightFind();
      return findResult({ error: error.message });
    }
    revealCurrentMatch();
    return findResult();
  };

  window.findSelect = index => {
    if (!findState?.matches[index]) return findResult();
    findState.current = index;
    highlightFind();
    revealCurrentMatch();
    return findResult();
  };

  function expandReplacement(template, groups) {
    if (!findState.search.isRegex) return template;
    return template.replace(/\$(\d+|&|\$)/g, (token, ref) => {
      if (ref === '$') return '$';
      if (ref === '&') return groups[0];
      return groups[Number(ref)] ?? '';
    });
  }

  function replaceMatch(match, template) {
    const replacement = expandReplacement(template, match.groups);
    match.range.deleteContents();
    if (replacement) match.range.insertNode(document.createTextNode(replacement));
  }

  window.findReplace = (index, template) => {
    const match = findState?.matches[index];
    if (!match || !isEditable) return findResult();
    replaceMatch(match, template);
    sync();
    runFind(findState.search, index);
    revealCurrentMatch();
    return findResult();
  };

  window.findReplaceAll = template => {
    if (!findState || !isEditable) return findResult({ replaced: 0 });
    let replaced = 0;
    for (const match of [...findState.matches].reverse()) {
      replaceMatch(match, template);
      replaced++;
    }
    sync();
    runFind(findState.search, 0);
    return findResult({ replaced });
  };

  window.selectedText = () => window.getSelection()?.toString() ?? '';

  function refreshFind() {
    if (!findState) return;
    try {
      runFind(findState.search, findState.current);
    } catch {
      return;
    }
    send('find', findResult());
  }

  document.addEventListener('input', () => {
    anchorCache = null;
    if (!findState) return;
    clearTimeout(findRefreshTimer);
    findRefreshTimer = setTimeout(refreshFind, 150);
  }, true);

  // -------------------------------------------------------------------------------------------------------------
  // Scroll alignment with the HTML pane, using each block's source line
  // -------------------------------------------------------------------------------------------------------------

  let ignoreScrollUntil = 0;
  let scrollFrame = null;

  function lineAnchors() {
    if (anchorCache) return anchorCache;
    const result = [{ line: 0, top: 0 }];
    for (const { el, line } of anchors) {
      if (!el.isConnected) continue;
      const rect = el.getBoundingClientRect();
      if (!rect.height || !rect.width) continue; // zero-size elements are not anchors
      const top = rect.top + window.scrollY;
      const last = result[result.length - 1];
      if (line > last.line && top > last.top) result.push({ line, top });
    }
    const totalLines = lineStarts.length;
    const bottom = document.documentElement.scrollHeight - window.innerHeight;
    const last = result[result.length - 1];
    if (totalLines > last.line && bottom > last.top) result.push({ line: totalLines, top: bottom });
    anchorCache = result;
    return result;
  }

  function lineAtOffset(y) {
    const list = lineAnchors();
    let k = 0;
    while (k + 1 < list.length && list[k + 1].top <= y) k++;
    const a = list[k];
    const b = list[k + 1];
    if (!b) return a.line;
    return a.line + ((y - a.top) / (b.top - a.top)) * (b.line - a.line);
  }

  function offsetAtLine(line) {
    const list = lineAnchors();
    let k = 0;
    while (k + 1 < list.length && list[k + 1].line <= line) k++;
    const a = list[k];
    const b = list[k + 1];
    if (!b) return a.top;
    return a.top + ((line - a.line) / (b.line - a.line)) * (b.top - a.top);
  }

  window.currentLine = () => lineAtOffset(window.scrollY);

  window.scrollToLine = line => {
    ignoreScrollUntil = performance.now() + 150;
    window.scrollTo(0, offsetAtLine(line));
  };

  window.addEventListener('scroll', () => {
    if (performance.now() < ignoreScrollUntil || scrollFrame) return;
    scrollFrame = requestAnimationFrame(() => {
      scrollFrame = null;
      send('scroll', window.currentLine());
    });
  });
  window.addEventListener('resize', () => { anchorCache = null; });
  document.addEventListener('load', () => { anchorCache = null; }, true); // images change the layout as they load

})();
