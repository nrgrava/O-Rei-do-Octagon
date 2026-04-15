BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

ALTER TABLE IF EXISTS profiles
  ADD COLUMN IF NOT EXISTS nickname TEXT,
  ADD COLUMN IF NOT EXISTS weight_category TEXT,
  ADD COLUMN IF NOT EXISTS avatar_url TEXT,
  ADD COLUMN IF NOT EXISTS credits INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS points INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS role TEXT DEFAULT 'user',
  ADD COLUMN IF NOT EXISTS team_id UUID,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL;

ALTER TABLE IF EXISTS fights
  ADD COLUMN IF NOT EXISTS fighter_a_odds INTEGER,
  ADD COLUMN IF NOT EXISTS fighter_b_odds INTEGER,
  ADD COLUMN IF NOT EXISTS rounds_count INTEGER DEFAULT 3,
  ADD COLUMN IF NOT EXISTS card_type TEXT DEFAULT 'main',
  ADD COLUMN IF NOT EXISTS is_main_event BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS winner_id UUID REFERENCES fighters(id),
  ADD COLUMN IF NOT EXISTS result_method TEXT,
  ADD COLUMN IF NOT EXISTS result_round INTEGER;

ALTER TABLE IF EXISTS predictions
  ADD COLUMN IF NOT EXISTS prediction_scope TEXT DEFAULT 'match',
  ADD COLUMN IF NOT EXISTS winner_points INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS method_points INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS round_points INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS points_earned INTEGER DEFAULT 0;

UPDATE predictions
SET prediction_scope = 'match'
WHERE prediction_scope IS NULL;

ALTER TABLE IF EXISTS predictions
  ALTER COLUMN prediction_scope SET DEFAULT 'match',
  ALTER COLUMN winner_points SET DEFAULT 0,
  ALTER COLUMN method_points SET DEFAULT 0,
  ALTER COLUMN round_points SET DEFAULT 0,
  ALTER COLUMN points_earned SET DEFAULT 0;

UPDATE predictions
SET
  winner_points = COALESCE(winner_points, 0),
  method_points = COALESCE(method_points, 0),
  round_points = COALESCE(round_points, 0),
  points_earned = COALESCE(points_earned, 0)
WHERE
  winner_points IS NULL OR
  method_points IS NULL OR
  round_points IS NULL OR
  points_earned IS NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'predictions_prediction_scope_check'
  ) THEN
    ALTER TABLE predictions
      ADD CONSTRAINT predictions_prediction_scope_check
      CHECK (prediction_scope IN ('match', 'event'));
  END IF;
END $$;

ALTER TABLE IF EXISTS predictions
  DROP CONSTRAINT IF EXISTS predictions_user_id_fight_id_key;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'predictions_user_id_fight_id_prediction_scope_key'
  ) THEN
    ALTER TABLE predictions
      ADD CONSTRAINT predictions_user_id_fight_id_prediction_scope_key
      UNIQUE (user_id, fight_id, prediction_scope);
  END IF;
END $$;

ALTER TABLE IF EXISTS challenges
  ADD COLUMN IF NOT EXISTS event_id UUID REFERENCES events(id),
  ADD COLUMN IF NOT EXISTS stake_amount INTEGER DEFAULT 5,
  ADD COLUMN IF NOT EXISTS prize_amount INTEGER DEFAULT 9,
  ADD COLUMN IF NOT EXISTS house_fee_percent INTEGER DEFAULT 10,
  ADD COLUMN IF NOT EXISTS cancellation_fee_percent INTEGER DEFAULT 30,
  ADD COLUMN IF NOT EXISTS match_type TEXT DEFAULT 'manual';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'challenges_match_type_check'
  ) THEN
    ALTER TABLE challenges
      ADD CONSTRAINT challenges_match_type_check
      CHECK (match_type IN ('manual', 'automatic'));
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'profiles_role_check'
  ) THEN
    ALTER TABLE profiles
      ADD CONSTRAINT profiles_role_check
      CHECK (role IN ('user', 'admin'));
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'fights_card_type_check'
  ) THEN
    ALTER TABLE fights
      ADD CONSTRAINT fights_card_type_check
      CHECK (card_type IN ('main', 'prelim'));
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'profiles_team_id_fkey'
  ) THEN
    ALTER TABLE profiles
      ADD CONSTRAINT profiles_team_id_fkey
      FOREIGN KEY (team_id) REFERENCES teams(id) ON DELETE SET NULL;
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_fights_event_id_order
  ON fights (event_id, order_index);

CREATE INDEX IF NOT EXISTS idx_predictions_user_scope
  ON predictions (user_id, prediction_scope, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_predictions_fight_id
  ON predictions (fight_id);

CREATE INDEX IF NOT EXISTS idx_challenges_event_status
  ON challenges (event_id, status);

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE invites ENABLE ROW LEVEL SECURITY;
ALTER TABLE events ENABLE ROW LEVEL SECURITY;
ALTER TABLE fighters ENABLE ROW LEVEL SECURITY;
ALTER TABLE fights ENABLE ROW LEVEL SECURITY;
ALTER TABLE predictions ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenges ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public profiles are viewable by everyone." ON profiles;
DROP POLICY IF EXISTS "Users can insert their own profile." ON profiles;
DROP POLICY IF EXISTS "Users can update own profile." ON profiles;
DROP POLICY IF EXISTS "Predictions are viewable by everyone." ON predictions;
DROP POLICY IF EXISTS "Users can insert their own predictions." ON predictions;
DROP POLICY IF EXISTS "Users can update their own predictions." ON predictions;
DROP POLICY IF EXISTS "Admins have full access to predictions." ON predictions;
DROP POLICY IF EXISTS "Admins can insert any prediction." ON predictions;
DROP POLICY IF EXISTS "Admins can update any prediction." ON predictions;
DROP POLICY IF EXISTS "Challenges are viewable by involved parties." ON challenges;
DROP POLICY IF EXISTS "Users can create challenges." ON challenges;
DROP POLICY IF EXISTS "Users can update their involved challenges." ON challenges;
DROP POLICY IF EXISTS "Admins have full access to challenges." ON challenges;
DROP POLICY IF EXISTS "Admins can insert any challenge." ON challenges;
DROP POLICY IF EXISTS "Admins can update any challenge." ON challenges;
DROP POLICY IF EXISTS "Admins can view all challenges." ON challenges;
DROP POLICY IF EXISTS "Admins have full access to events." ON events;
DROP POLICY IF EXISTS "Admins have full access to fighters." ON fighters;
DROP POLICY IF EXISTS "Admins have full access to fights." ON fights;
DROP POLICY IF EXISTS "Admins have full access to teams." ON teams;
DROP POLICY IF EXISTS "Admins can manage invites." ON invites;
DROP POLICY IF EXISTS "Anyone can verify an invite code." ON invites;
DROP POLICY IF EXISTS "Anyone can view events." ON events;
DROP POLICY IF EXISTS "Anyone can view fighters." ON fighters;
DROP POLICY IF EXISTS "Anyone can view fights." ON fights;
DROP POLICY IF EXISTS "Anyone can view teams." ON teams;

CREATE POLICY "Public profiles are viewable by everyone." ON profiles
  FOR SELECT USING (true);

CREATE POLICY "Users can insert their own profile." ON profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can update own profile." ON profiles
  FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Predictions are viewable by everyone." ON predictions
  FOR SELECT USING (true);

CREATE POLICY "Users can insert their own predictions." ON predictions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own predictions." ON predictions
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Admins have full access to predictions." ON predictions
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins can insert any prediction." ON predictions
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins can update any prediction." ON predictions
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Challenges are viewable by involved parties." ON challenges
  FOR SELECT USING (
    auth.uid() = challenger_id OR auth.uid() = challenged_id
  );

CREATE POLICY "Users can create challenges." ON challenges
  FOR INSERT WITH CHECK (auth.uid() = challenger_id);

CREATE POLICY "Users can update their involved challenges." ON challenges
  FOR UPDATE USING (
    auth.uid() = challenger_id OR auth.uid() = challenged_id
  );

CREATE POLICY "Admins have full access to challenges." ON challenges
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins can insert any challenge." ON challenges
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins can update any challenge." ON challenges
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins can view all challenges." ON challenges
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins have full access to events." ON events
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins have full access to fighters." ON fighters
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins have full access to fights." ON fights
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins have full access to teams." ON teams
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Admins can manage invites." ON invites
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
  );

CREATE POLICY "Anyone can verify an invite code." ON invites
  FOR SELECT USING (true);

CREATE POLICY "Anyone can view events." ON events
  FOR SELECT USING (true);

CREATE POLICY "Anyone can view fighters." ON fighters
  FOR SELECT USING (true);

CREATE POLICY "Anyone can view fights." ON fights
  FOR SELECT USING (true);

CREATE POLICY "Anyone can view teams." ON teams
  FOR SELECT USING (true);

CREATE OR REPLACE FUNCTION handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS set_updated_at ON profiles;
CREATE TRIGGER set_updated_at
BEFORE UPDATE ON profiles
FOR EACH ROW
EXECUTE FUNCTION handle_updated_at();

COMMIT;
