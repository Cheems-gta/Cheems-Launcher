"""Release 39.22 evidence contract. Does not access the network."""
import json
from pathlib import Path
import unittest

from shaders import shadersmod_evidence

ROOT = Path(__file__).resolve().parent


class SnapshotTests(unittest.TestCase):
    def test_inventory_and_sources_match_original_pairs(self):
        baseline = json.loads((ROOT / 'baseline.json').read_text())
        evidence = json.loads((ROOT / 'evidence.json').read_text())
        inventory = json.loads((ROOT / 'inventory-39.22.json').read_text())
        self.assertEqual(len(baseline), 560)
        self.assertEqual(len({r['mc'] for r in baseline}), 105)
        self.assertEqual(len({r['loader'] for r in baseline}), 17)
        self.assertEqual(len(evidence), len(baseline))
        keys = {r['mc'] + '/' + r['loader'] for r in baseline}
        self.assertEqual(len(keys), len(baseline))
        self.assertEqual(keys, set(inventory))
        for original, row in zip(baseline, evidence):
            self.assertEqual(original, {k: row[k] for k in original})
            entry = inventory[row['mc'] + '/' + row['loader']]
            if entry.get('verified'):
                self.assertGreater(entry['verified'], 0)
                self.assertTrue(entry['routes'])
                self.assertNotIn('error', entry)
            if entry['routes']:
                self.assertTrue(row['mojang'])
                self.assertTrue(row['evidence'])
            for record in row['evidence']:
                self.assertTrue(record['release'])
                self.assertTrue(record['source'].startswith('https://'))

    def test_historical_shader_source_requires_author_and_exact_game(self):
        header = ('data-index="1" data-author-id="7736116" data-id="25214091" '
                  'href="/members/karyonix" id="forum-post-body-1"\n')
        title = 'Shaders Mod v2.3.0 Forge Edition for Minecraft 1.7.10 (2014-10-01)'
        def read(html):
            return shadersmod_evidence({'1.7', '1.7.10'}, lambda _: html.encode())
        self.assertEqual(set(read(header + title)), {('1.7.10', 'ShadersMod')})
        self.assertFalse(read(header.replace('7736116', '123') + title))
        for divider in ('<blockquote>', 'data-index="2"'):
            self.assertFalse(read(header + divider + '\n' + title))
