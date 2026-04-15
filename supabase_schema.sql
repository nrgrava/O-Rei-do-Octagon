-- O REI DO OCTAGON - SQL Schema

-- 1. Profiles Table
CREATE TABLE IF NOT EXISTS profiles (
  id UUID REFERENCES auth.users ON DELETE CASCADE PRIMARY KEY,
  email TEXT UNIQUE NOT NULL,
  full_name TEXT,
  nickname TEXT,
  weight_category TEXT,
  avatar_url TEXT,
  credits INTEGER DEFAULT 0,
  points INTEGER DEFAULT 0,
  role TEXT DEFAULT 'user' CHECK (role IN ('user', 'admin')),
  team_id UUID,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- 2. Teams Table
CREATE TABLE IF NOT EXISTS teams (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT UNIQUE NOT NULL,
  logo_url TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- 3. Invites Table
CREATE TABLE IF NOT EXISTS invites (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,
  used_by UUID REFERENCES auth.users(id),
  created_by UUID REFERENCES auth.users(id),
  is_used BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- 4. Events Table
CREATE TABLE IF NOT EXISTS events (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  date TIMESTAMP WITH TIME ZONE NOT NULL,
  location TEXT,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- 5. Fighters Table
CREATE TABLE IF NOT EXISTS fighters (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  nickname TEXT,
  category TEXT,
  record TEXT,
  photo_url TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- 6. Fights Table
CREATE TABLE IF NOT EXISTS fights (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  event_id UUID REFERENCES events(id) ON DELETE CASCADE,
  fighter_a_id UUID REFERENCES fighters(id),
  fighter_b_id UUID REFERENCES fighters(id),
  fighter_a_odds INTEGER,
  fighter_b_odds INTEGER,
  order_index INTEGER DEFAULT 0,
  rounds_count INTEGER DEFAULT 3,
  card_type TEXT DEFAULT 'main', -- 'main' (Principal), 'prelim' (Preliminar)
  is_main_event BOOLEAN DEFAULT FALSE,
  winner_id UUID REFERENCES fighters(id),
  result_method TEXT, -- 'KO/TKO', 'Submission', 'Decision'
  result_round INTEGER,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE fights ADD COLUMN IF NOT EXISTS fighter_a_odds INTEGER;
ALTER TABLE fights ADD COLUMN IF NOT EXISTS fighter_b_odds INTEGER;

-- 7. Predictions Table
CREATE TABLE IF NOT EXISTS predictions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  fight_id UUID REFERENCES fights(id) ON DELETE CASCADE,
  prediction_scope TEXT DEFAULT 'match' CHECK (prediction_scope IN ('match', 'event')),
  winner_id UUID REFERENCES fighters(id),
  method TEXT,
  round INTEGER,
  winner_points INTEGER DEFAULT 0,
  method_points INTEGER DEFAULT 0,
  round_points INTEGER DEFAULT 0,
  points_earned INTEGER DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
  UNIQUE(user_id, fight_id, prediction_scope)
);

ALTER TABLE predictions
  ADD COLUMN IF NOT EXISTS prediction_scope TEXT DEFAULT 'match'
  CHECK (prediction_scope IN ('match', 'event')),
  ADD COLUMN IF NOT EXISTS winner_points INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS method_points INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS round_points INTEGER DEFAULT 0;

-- 8. Challenges Table
CREATE TABLE IF NOT EXISTS challenges (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  challenger_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  challenged_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined')),
  cancelled_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- RLS (Row Level Security)

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE invites ENABLE ROW LEVEL SECURITY;
ALTER TABLE events ENABLE ROW LEVEL SECURITY;
ALTER TABLE fighters ENABLE ROW LEVEL SECURITY;
ALTER TABLE fights ENABLE ROW LEVEL SECURITY;
ALTER TABLE predictions ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenges ENABLE ROW LEVEL SECURITY;

-- Profiles Policies
CREATE POLICY "Public profiles are viewable by everyone." ON profiles FOR SELECT USING (true);
CREATE POLICY "Users can insert their own profile." ON profiles FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "Users can update own profile." ON profiles FOR UPDATE USING (auth.uid() = id);

-- Predictions Policies
CREATE POLICY "Predictions are viewable by everyone." ON predictions FOR SELECT USING (true);
CREATE POLICY "Users can insert their own predictions." ON predictions FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update their own predictions." ON predictions FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Admins have full access to predictions." ON predictions FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);
CREATE POLICY "Admins can insert any prediction." ON predictions FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);
CREATE POLICY "Admins can update any prediction." ON predictions FOR UPDATE USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);

-- Challenges Policies
CREATE POLICY "Challenges are viewable by involved parties." ON challenges FOR SELECT USING (
  auth.uid() = challenger_id OR auth.uid() = challenged_id
);
CREATE POLICY "Users can create challenges." ON challenges FOR INSERT WITH CHECK (
  auth.uid() = challenger_id
);
CREATE POLICY "Users can update their involved challenges." ON challenges FOR UPDATE USING (
  auth.uid() = challenger_id OR auth.uid() = challenged_id
);

ALTER TABLE challenges
  ADD COLUMN IF NOT EXISTS event_id UUID REFERENCES events(id),
  ADD COLUMN IF NOT EXISTS stake_amount INTEGER DEFAULT 5,
  ADD COLUMN IF NOT EXISTS prize_amount INTEGER DEFAULT 9,
  ADD COLUMN IF NOT EXISTS house_fee_percent INTEGER DEFAULT 10,
  ADD COLUMN IF NOT EXISTS cancellation_fee_percent INTEGER DEFAULT 30,
  ADD COLUMN IF NOT EXISTS match_type TEXT DEFAULT 'manual' CHECK (match_type IN ('manual','automatic'));

-- Admin Policies
CREATE POLICY "Admins have full access to challenges." ON challenges FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);
CREATE POLICY "Admins can insert any challenge." ON challenges FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);
CREATE POLICY "Admins can update any challenge." ON challenges FOR UPDATE USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);
CREATE POLICY "Admins can view all challenges." ON challenges FOR SELECT USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);

CREATE POLICY "Admins have full access to events." ON events FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);

CREATE POLICY "Admins have full access to fighters." ON fighters FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);

CREATE POLICY "Admins have full access to fights." ON fights FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);

CREATE POLICY "Admins have full access to teams." ON teams FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);

-- Invites Policies
CREATE POLICY "Admins can manage invites." ON invites FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);

CREATE POLICY "Anyone can verify an invite code." ON invites FOR SELECT USING (true);

-- Public Read Policies
CREATE POLICY "Anyone can view events." ON events FOR SELECT USING (true);
CREATE POLICY "Anyone can view fighters." ON fighters FOR SELECT USING (true);
CREATE POLICY "Anyone can view fights." ON fights FOR SELECT USING (true);
CREATE POLICY "Anyone can view teams." ON teams FOR SELECT USING (true);

-- Trigger for updated_at on profiles
CREATE OR REPLACE FUNCTION handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER set_updated_at
BEFORE UPDATE ON profiles
FOR EACH ROW
EXECUTE FUNCTION handle_updated_at();
