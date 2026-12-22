"""
Orchestration du pipeline Taghazout : collecte, puis transformation dbt.

Lancement :
    python3 pipeline.py

En production (GitHub Actions), dbt utilise la cible 'prod' et le compte de
service ; en local, la cible par defaut 'dev' et les identifiants gcloud.
"""

import logging
import os
import subprocess
import sys

sys.path.append("collecte")
from collecte import (  # noqa: E402
    actualiser_historique,
    charger_previsions,
    collecter_previsions,
    enrichir,
)

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

DOSSIER_DBT = "transformation/taghazout_transform"

# Sur GitHub Actions, DBT_TARGET vaut 'prod' ; en local la variable est absente
# et dbt prend la cible par defaut du profil.
CIBLE_DBT = os.getenv("DBT_TARGET")


def etape_collecte():
    """Conserver les prévisions à jour même si une archive est indisponible."""
    charger_previsions(enrichir(collecter_previsions()))
    try:
        actualiser_historique()
    except Exception as erreur:
        logger.exception("Historique en retard, poursuite du build des prévisions")
        return erreur
    return None


def etape_transformation():
    """Construit les modeles dbt, puis lance les tests de qualite."""
    logger.info("=== Transformation dbt ===")

    cible = ["--target", CIBLE_DBT] if CIBLE_DBT else []

    # 'build' plutot que 'run' : il enchaine les modeles ET leurs tests, et
    # s'arrete au premier echec. Un modele qui ne passe pas ses tests ne doit
    # pas alimenter ceux qui en dependent.
    subprocess.run(
        ["dbt", "build", "--project-dir", DOSSIER_DBT, *cible],
        check=True,
    )


def main():
    """Enchaine les deux etapes, dans cet ordre."""
    retard = etape_collecte()
    etape_transformation()
    if retard is not None:
        raise retard
    logger.info("Pipeline termine.")


if __name__ == "__main__":
    main()
