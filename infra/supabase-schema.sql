-- ============================================
-- SENTINELA AI - Database Schema (Supabase)
-- ============================================

-- 1. Extensões necessárias
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 2. Tabela de Alertas
CREATE TABLE IF NOT EXISTS alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    camera_id VARCHAR(100) NOT NULL,
    timestamp TIMESTAMPTZ NOT NULL,
    initial_confidence DECIMAL(5,2) NOT NULL CHECK (initial_confidence >= 0 AND initial_confidence <= 1),
    is_verified_threat BOOLEAN DEFAULT false,
    ai_description TEXT,
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'verified', 'dismissed', 'archived')),
    metadata JSONB,
    video_clip_url TEXT,
    snapshot_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Tabela de Câmeras (Opcional - para multi-tenant)
CREATE TABLE IF NOT EXISTS cameras (
    id VARCHAR(100) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    location TEXT,
    rtsp_url TEXT,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'maintenance')),
    owner_id UUID,  -- Referência ao usuário (Supabase Auth)
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3.1. Tabela de Dispositivos de Usuário (FCM Tokens)
CREATE TABLE IF NOT EXISTS user_devices (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL,
    fcm_token TEXT NOT NULL UNIQUE,
    platform VARCHAR(20) CHECK (platform IN ('android', 'ios', 'web')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3.2. Tabela de Eventos de Pânico
CREATE TABLE IF NOT EXISTS panic_events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    camera_id VARCHAR(100) NOT NULL,
    user_id UUID NOT NULL,
    timestamp TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. Índices (Performance)
CREATE INDEX IF NOT EXISTS idx_alerts_camera_id ON alerts(camera_id);
CREATE INDEX IF NOT EXISTS idx_alerts_timestamp ON alerts(timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_alerts_status ON alerts(status);
CREATE INDEX IF NOT EXISTS idx_alerts_is_verified_threat ON alerts(is_verified_threat);
CREATE INDEX IF NOT EXISTS idx_cameras_owner_id ON cameras(owner_id);

-- 5. Trigger para updated_at
CREATE OR REPLACE FUNCTION update_modified_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_alerts_modtime
BEFORE UPDATE ON alerts
FOR EACH ROW
EXECUTE FUNCTION update_modified_column();

-- 6. Row Level Security (RLS)
ALTER TABLE alerts ENABLE ROW LEVEL SECURITY;
ALTER TABLE cameras ENABLE ROW LEVEL SECURITY;

-- Policy: Usuários autenticados podem ler SEUS alertas
CREATE POLICY "Users can read own alerts"
ON alerts FOR SELECT
TO authenticated
USING (
    camera_id IN (
        SELECT id FROM cameras WHERE owner_id = auth.uid()
    )
);

-- Policy: Backend/Service pode inserir alertas
CREATE POLICY "Service role can insert alerts"
ON alerts FOR INSERT
TO service_role
WITH CHECK (true);

-- Policy: Backend/Service pode atualizar alertas
CREATE POLICY "Service role can update alerts"
ON alerts FOR UPDATE
TO service_role
USING (true);

-- Policy: Usuários podem ler SUAS câmeras
CREATE POLICY "Users can read own cameras"
ON cameras FOR SELECT
TO authenticated
USING (owner_id = auth.uid());

-- Policy: Usuários podem criar câmeras
CREATE POLICY "Users can insert own cameras"
ON cameras FOR INSERT
TO authenticated
WITH CHECK (owner_id = auth.uid());

-- 7. Storage Policies (executar no painel Storage do Supabase)
-- Bucket: alert-clips
-- Policy 1: Backend pode fazer upload
/*
CREATE POLICY "Backend can upload clips"
ON storage.objects FOR INSERT
TO service_role
WITH CHECK (bucket_id = 'alert-clips');
*/

-- Policy 2: Usuários autenticados podem ler
/*
CREATE POLICY "Authenticated users can read clips"
ON storage.objects FOR SELECT
TO authenticated
USING (bucket_id = 'alert-clips');
*/

-- 8. Função para buscar alertas recentes (exemplo)
CREATE OR REPLACE FUNCTION get_recent_alerts(user_id UUID, limit_count INT DEFAULT 50)
RETURNS TABLE (
    id UUID,
    camera_id VARCHAR,
    timestamp TIMESTAMPTZ,
    confidence DECIMAL,
    is_threat BOOLEAN,
    description TEXT,
    status VARCHAR,
    snapshot_url TEXT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        a.id,
        a.camera_id,
        a.timestamp,
        a.initial_confidence,
        a.is_verified_threat,
        a.ai_description,
        a.status,
        a.snapshot_url
    FROM alerts a
    INNER JOIN cameras c ON a.camera_id = c.id
    WHERE c.owner_id = user_id
    ORDER BY a.timestamp DESC
    LIMIT limit_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
