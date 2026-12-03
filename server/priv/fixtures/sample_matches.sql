INSERT INTO matches VALUES
  ('NA1_1001', 'player_1', '18.7', 3, 1, 'local_personal', 1795700000),
  ('NA1_1002', 'player_1', '18.7', 3, 2, 'local_personal', 1795703600),
  ('NA1_1003', 'player_1', '18.7', 3, 6, 'local_personal', 1795707200),
  ('NA1_1004', 'player_1', '18.7', 2, 3, 'local_personal', 1795710800),
  ('NA1_1005', 'player_1', '18.6', 3, 8, 'local_personal', 1795600000);

INSERT INTO match_units (match_id, puuid, unit_id, star_level, item_count, unit_idx) VALUES
  ('NA1_1001', 'player_1', 'ahri', 2, 3, 0),
  ('NA1_1001', 'player_1', 'hecarim', 2, 2, 1),
  ('NA1_1002', 'player_1', 'ahri', 2, 3, 0),
  ('NA1_1002', 'player_1', 'hecarim', 2, 2, 1),
  ('NA1_1003', 'player_1', 'ahri', 1, 2, 0),
  ('NA1_1003', 'player_1', 'lux', 2, 1, 1),
  ('NA1_1004', 'player_1', 'ezreal', 2, 3, 0),
  ('NA1_1005', 'player_1', 'ahri', 2, 3, 0);

INSERT INTO match_unit_items (match_id, puuid, unit_id, item_id, slot_idx) VALUES
  ('NA1_1001', 'player_1', 'ahri', 'shojin', 0),
  ('NA1_1001', 'player_1', 'ahri', 'rabadons', 1),
  ('NA1_1001', 'player_1', 'ahri', 'nashors', 2),
  ('NA1_1002', 'player_1', 'ahri', 'nashors', 0),
  ('NA1_1002', 'player_1', 'ahri', 'shojin', 1),
  ('NA1_1002', 'player_1', 'ahri', 'rabadons', 2),
  ('NA1_1003', 'player_1', 'ahri', 'bt', 0),
  ('NA1_1003', 'player_1', 'ahri', 'shojin', 1),
  ('NA1_1004', 'player_1', 'ezreal', 'shojin', 0),
  ('NA1_1004', 'player_1', 'ezreal', 'ie', 1),
  ('NA1_1004', 'player_1', 'ezreal', 'lw', 2);

INSERT INTO match_traits VALUES
  ('NA1_1001', 'player_1', 'arcanist', 4),
  ('NA1_1002', 'player_1', 'arcanist', 4),
  ('NA1_1003', 'player_1', 'arcanist', 2),
  ('NA1_1004', 'player_1', 'elderwood', 5);

INSERT INTO match_augments VALUES
  ('NA1_1001', 'player_1', '2-1', 'pandoras', 1),
  ('NA1_1001', 'player_1', '2-1', 'cursed_crown', 0),
  ('NA1_1002', 'player_1', '2-1', 'pandoras', 1),
  ('NA1_1003', 'player_1', '2-1', 'cursed_crown', 1),
  ('NA1_1004', 'player_1', '2-1', 'healing_orbs', 1);
