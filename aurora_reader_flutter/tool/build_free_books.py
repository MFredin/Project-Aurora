#!/usr/bin/env python3
"""Builds web/free_books/index.json, the searchable list of free books.

Uses Project Gutenberg's official weekly catalogue (their website itself must
not be crawled). Only books whose every listed author, translator and editor
died more than 70 years ago are kept, so that they are free to use in the EU as
well as the US. Books with unknown dates are left out.

Usage: build_free_books.py [catalogue.csv]
If the download fails and an index already exists, that one is kept.
"""
import csv
import datetime
import io
import json
import os
import re
import sys
import urllib.request

CATALOGUE = 'https://www.gutenberg.org/cache/epub/feeds/pg_catalog.csv'
AGENT = 'Ravnory/1.0 (+https://mfredin.github.io/Project-Aurora)'
OUTPUT = os.path.join(os.path.dirname(__file__), '..', 'web', 'free_books',
                      'index.json')

# "Carroll, Lewis, 1832-1898 [Translator]"
DATES = re.compile(r'(\d+)\??\s*(BCE)?\s*-\s*(\d+)\??\s*(BCE)?'
                   r'(?:\s*\[[^\]]*\])?\s*$')
ROLE = re.compile(r'\s*\[[^\]]*\]\s*$')


def died_by(person, year):
    match = DATES.search(person)
    if not match:
        return False
    return bool(match.group(4)) or int(match.group(3)) <= year


def name(person):
    """'Carroll, Lewis, 1832-1898' -> 'Lewis Carroll'."""
    person = DATES.sub('', ROLE.sub('', person)).strip(' ,')
    person = re.sub(r'\s*\([^)]*\)', '', person)
    parts = [p.strip() for p in person.split(',') if p.strip()]
    return ' '.join(parts[1:2] + parts[:1])


def entries(rows, today=None):
    # Copyright runs to the end of the 70th year after death.
    last_free = (today or datetime.date.today()).year - 71
    books = []
    for row in rows:
        people = [p.strip() for p in row['Authors'].split(';') if p.strip()]
        if row['Type'] != 'Text' or not people:
            continue
        if not all(died_by(p, last_free) for p in people):
            continue
        authors = [name(p) for p in people if not ROLE.search(p)] or [name(people[0])]
        books.append([
            int(row['Text#']),
            ' '.join(row['Title'].split()),
            ', '.join(authors[:2]),
            row['Language'],
        ])
    return books


def main():
    csv.field_size_limit(10**7)
    try:
        if len(sys.argv) > 1:
            text = open(sys.argv[1], encoding='utf-8').read()
        else:
            request = urllib.request.Request(CATALOGUE, headers={'User-Agent': AGENT})
            text = urllib.request.urlopen(request, timeout=300).read().decode('utf-8')
        books = entries(csv.DictReader(io.StringIO(text)))
        if len(books) < 10000:
            raise ValueError(f'only {len(books)} books; the catalogue looks wrong')
    except Exception as error:
        if os.path.exists(OUTPUT):
            print(f'Keeping the existing list: {error}')
            return
        raise
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    with open(OUTPUT, 'w', encoding='utf-8') as out:
        json.dump(books, out, ensure_ascii=False, separators=(',', ':'))
    print(f'{len(books)} books, {os.path.getsize(OUTPUT) // 1024} KB')


if __name__ == '__main__':
    main()
