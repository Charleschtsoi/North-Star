"""合盤 compatibility engine (NS-36)."""

from engine.compatibility.bazi_relations import (
    analyze_bazi_relations,
    analyze_wuxing_complement,
    element_of_stem,
    find_branch_clashes,
    find_branch_harmonies,
    find_branch_harms,
    find_branch_punishments,
    find_stem_combinations,
)
from engine.compatibility.scoring import (
    CATEGORIES,
    CompatibilityChart,
    RelationshipCategory,
    score_bazi_detailed,
    score_dual_compatibility,
    score_ziwei_detailed,
)
from engine.compatibility.ziwei_relations import (
    analyze_ming_star_pairing,
    analyze_sihua_mutual,
    analyze_spouse_palace_cross,
    analyze_ziwei_relations,
)

__all__ = [
    "CATEGORIES",
    "CompatibilityChart",
    "RelationshipCategory",
    "analyze_bazi_relations",
    "analyze_ming_star_pairing",
    "analyze_sihua_mutual",
    "analyze_spouse_palace_cross",
    "analyze_wuxing_complement",
    "analyze_ziwei_relations",
    "element_of_stem",
    "find_branch_clashes",
    "find_branch_harmonies",
    "find_branch_harms",
    "find_branch_punishments",
    "find_stem_combinations",
    "score_bazi_detailed",
    "score_dual_compatibility",
    "score_ziwei_detailed",
]
