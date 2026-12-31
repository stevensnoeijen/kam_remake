#!/usr/bin/env python3
"""Check that {$IF..}/{$ENDIF}/{$IFEND} directives are balanced in Pascal sources.

Usage: check-ifdefs.py FILE...   (files which are not Pascal sources are ignored)
"""
import re
import sys

EXTENSIONS = ('.pas', '.inc', '.lpr', '.dpr', '.pp')

# Strings and line comments are matched so that braces inside them are skipped
TOKEN = re.compile(r"'[^'\n]*'|//[^\n]*|\{.*?\}|\(\*.*?\*\)|\{|\(\*", re.S)
DIRECTIVE = re.compile(r'(?:\{|\(\*)\$([A-Za-z]+)')

OPEN = {'IF', 'IFDEF', 'IFNDEF', 'IFOPT'}
CLOSE = {'ENDIF', 'IFEND'}
MIDDLE = {'ELSE', 'ELSEIF'}


def check(text):
    """Return a list of (line, message)."""
    errors, stack = [], []
    for token in TOKEN.finditer(text):
        directive = DIRECTIVE.match(token.group())
        if not directive:
            continue
        name = directive.group(1).upper()
        line = text.count('\n', 0, token.start()) + 1
        if name in OPEN:
            stack.append((line, name))
        elif name in CLOSE or name in MIDDLE:
            if not stack:
                errors.append((line, '{$%s} without an opening {$IF..}' % name))
            elif name in CLOSE:
                stack.pop()
    errors += [(line, '{$%s} is never closed' % name) for line, name in stack]
    return errors


def main(paths):
    failed = False
    checked = 0
    for path in paths:
        if not path.lower().endswith(EXTENSIONS):
            continue
        # Latin-1 maps every byte, sources have mixed encodings and only ASCII matters here
        with open(path, encoding='latin-1') as source:
            errors = check(source.read())
        checked += 1
        for line, message in errors:
            print('%s:%d: %s' % (path, line, message))
            failed = True
    print('Checked {$IF..} balance of %d file(s)' % checked)
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
