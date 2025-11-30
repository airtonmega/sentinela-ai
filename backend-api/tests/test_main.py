import pytest
from fastapi.testclient import TestClient
from unittest.mock import Mock, patch
import sys
import os

# Add parent directory to path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from main import app

client = TestClient(app)


class TestHealthEndpoint:
    """Test health check endpoint"""
    
    def test_health_check_returns_200(self):
        response = client.get("/")
        assert response.status_code == 200
        assert response.json()["status"] == "ok"
        assert response.json()["service"] == "Sentinela AI Backend"


class TestEdgeAlertWebhook:
    """Test edge alert webhook endpoint"""
    
    @patch('main.verify_threat_with_gemini')
    @patch('main.supabase')
    def test_receive_alert_success(self, mock_supabase, mock_gemini):
        # Mock Gemini response
        mock_gemini.return_value = {
            "is_threat": True,
            "description": "Person with weapon detected"
        }
        
        # Mock Supabase
        mock_supabase.table.return_value.insert.return_value.execute.return_value = Mock()
        
        payload = {
            "camera_id": "camera_test_01",
            "timestamp": "2024-01-01T10:00:00Z",
            "confidence": 0.85,
            "image_base64": "base64encodedimage",
            "metadata": {"location": "Test"}
        }
        
        response = client.post("/webhook/edge-alert", json=payload)
        
        assert response.status_code == 200
        assert response.json()["status"] == "received"
    
    def test_receive_alert_missing_fields(self):
        """Test validation"""
        payload = {
            "camera_id": "camera_01"
            # Missing required fields
        }
        
        response = client.post("/webhook/edge-alert", json=payload)
        assert response.status_code == 422  # Unprocessable Entity
    
    @patch('main.verify_threat_with_gemini')
    @patch('main.supabase', None)
    def test_receive_alert_no_supabase(self, mock_gemini):
        """Test when Supabase is not configured"""
        mock_gemini.return_value = {"is_threat": False, "description": "Test"}
        
        payload = {
            "camera_id": "camera_01",
            "timestamp": "2024-01-01T10:00:00Z",
            "confidence": 0.75,
            "image_base64": "test"
        }
        
        response = client.post("/webhook/edge-alert", json=payload)
        # Should not crash, just log warning
        assert response.status_code == 200


class TestVertexAIIntegration:
    """Test Vertex AI integration"""
    
    @patch('main.GenerativeModel')
    def test_gemini_threat_verification(self, mock_model):
        """Test Gemini threat verification logic"""
        # Mock Gemini response
        mock_response = Mock()
        mock_response.text = '{"is_threat": true, "description": "Weapon detected"}'
        mock_model.return_value.generate_content.return_value = mock_response
        
        # Test would require actual implementation
        # This is a placeholder for integration tests


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
