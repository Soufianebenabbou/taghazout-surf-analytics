import unittest
from datetime import datetime, timedelta
from unittest.mock import patch
import os

import pandas as pd

with patch.dict(os.environ, GCP_PROJECT_ID="test"), patch("google.cloud.bigquery.Client"):
    from collecte import collecte as c


class ArchiveTest(unittest.TestCase):
    def test_leap(self):
        plages = list(c.plages_manquantes(set(), "2024-01-01", "2025-12-31"))
        self.assertEqual(len(plages), 3)
        self.assertEqual(plages[-1][1], "2025-12-31")

    def test_gap(self):
        heures = {datetime(2026, 1, 1) + timedelta(hours=i) for i in range(72)}
        self.assertFalse(list(c.plages_manquantes(heures,"2026-01-01","2026-01-03")))
        heures.remove(datetime(2026,1,2,10))
        self.assertEqual(list(c.plages_manquantes(heures,"2026-01-01","2026-01-03")),
                         [("2026-01-02","2026-01-02")])

    def test_refuse_partial(self):
        with patch.object(c, 'appeler_api', return_value=pd.DataFrame({'time':['2026-01-01T00:00']})):
            with self.assertRaises(ValueError):
                c.collecter_historique('2026-01-01','2026-01-01')
