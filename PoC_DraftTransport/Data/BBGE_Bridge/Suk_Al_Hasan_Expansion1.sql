-- Ability Draft BBGE bridge copy. Original source: BBG Expanded 2.1 (Africa/SwahiliAlHasanibn/Core/Gameplay/Suk_Al_Hasan_Expansion1.sql).
-- Bundled so leader content exists even when BBGE LeaderPlayable criteria skip these files.
-- INSERT/UPDATE guarded with OR IGNORE and temp tables dropped first for safe coexistence with BBGE originals.
-- Suk_SwahiliSwahili_Expansion1
-- Author: Sukrit
-- DateCreated: 2/13/2018 8:53:59 PM
--==========================================================================================================================
UPDATE OR IGNORE Buildings
SET Description = 'LOC_BUILDING_SUK_PILLAR_TOMB_XP1_DESCRIPTION'
WHERE BuildingType = 'BUILDING_SUK_PILLAR_TOMB';
--==========================================================================================================================\
-- MomentIllustrations
--==========================================================================================================================
INSERT OR IGNORE INTO MomentIllustrations
		(MomentIllustrationType, 					MomentDataType,				GameDataType,						Texture)
VALUES	('MOMENT_ILLUSTRATION_UNIQUE_UNIT', 		'MOMENT_DATA_UNIT',			'UNIT_SUK_JAHAZI',					'Moment_UniqueUnit_Suk_Swahili.dds'),
		('MOMENT_ILLUSTRATION_UNIQUE_BUILDING', 	'MOMENT_DATA_BUILDING',		'BUILDING_SUK_PILLAR_TOMB',			'Moment_Infrastructure_Suk_Swahili.dds');
--==========================================================================================================================
--==========================================================================================================================