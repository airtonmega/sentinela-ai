import cv2
import numpy as np
from openvino.runtime import Core
from pathlib import Path
from typing import List, Tuple, Optional
import time

class FrameBuffer:
    """
    Buffer circular para armazenar os últimos 5 segundos de frames.
    Usado para criar o clip com 5s de pré-evento.
    """
    def __init__(self, fps: int = 15, duration_seconds: int = 5):
        self.fps = fps
        self.duration_seconds = duration_seconds
        self.max_frames = fps * duration_seconds
        self.buffer: List[np.ndarray] = []
        
    def add(self, frame: np.ndarray):
        """Adiciona um frame ao buffer."""
        self.buffer.append(frame.copy())
        if len(self.buffer) > self.max_frames:
            self.buffer.pop(0)
    
    def get_all(self) -> List[np.ndarray]:
        """Retorna todos os frames do buffer."""
        return self.buffer.copy()
    
    def clear(self):
        """Limpa o buffer."""
        self.buffer.clear()


class YOLOv8OpenVINODetector:
    """
    Detector de pessoas usando YOLOv8 otimizado com OpenVINO.
    """
    def __init__(self, model_path: str, confidence_threshold: float = 0.6):
        self.confidence_threshold = confidence_threshold
        self.ie = Core()
        
        # Carregar modelo OpenVINO
        print(f"Carregando modelo OpenVINO: {model_path}")
        self.model = self.ie.read_model(model=model_path)
        self.compiled_model = self.ie.compile_model(model=self.model, device_name="CPU")
        
        # Input/Output layers
        self.input_layer = self.compiled_model.input(0)
        self.output_layer = self.compiled_model.output(0)
        
        # Dimensões do input
        self.input_shape = self.input_layer.shape
        print(f"Input Shape: {self.input_shape}")
        
    def preprocess(self, frame: np.ndarray) -> np.ndarray:
        """
        Preprocessa o frame para o formato esperado pelo modelo.
        """
        input_h, input_w = self.input_shape[2], self.input_shape[3]
        resized = cv2.resize(frame, (input_w, input_h))
        
        # Normalizar e converter para formato NCHW
        input_tensor = resized.transpose(2, 0, 1)  # HWC -> CHW
        input_tensor = np.expand_dims(input_tensor, 0)  # Add batch dimension
        input_tensor = input_tensor.astype(np.float32) / 255.0
        
        return input_tensor
    
    def postprocess(self, predictions: np.ndarray, original_shape: Tuple[int, int]) -> List[dict]:
        """
        Processa as predições do modelo.
        Retorna lista de detecções com formato: [{"class": "person", "confidence": 0.85, "bbox": [x1,y1,x2,y2]}]
        """
        detections = []
        
        # YOLOv8 output format: (1, 84, 8400) -> [batch, features, detections]
        # features = [x_center, y_center, width, height, class0_conf, class1_conf, ...]
        predictions = predictions[0]  # Remove batch dimension
        
        # Transpor para facilitar iteração
        predictions = predictions.T  # (8400, 84)
        
        for pred in predictions:
            # Extrair coordenadas e scores
            x_center, y_center, width, height = pred[:4]
            class_scores = pred[4:]
            
            # Encontrar classe com maior confiança
            class_id = np.argmax(class_scores)
            confidence = class_scores[class_id]
            
            # Filtrar apenas "person" (class_id = 0 no COCO dataset) com confiança suficiente
            if class_id == 0 and confidence >= self.confidence_threshold:
                # Converter de center format para corner format
                x1 = int((x_center - width / 2) * original_shape[1])
                y1 = int((y_center - height / 2) * original_shape[0])
                x2 = int((x_center + width / 2) * original_shape[1])
                y2 = int((y_center + height / 2) * original_shape[0])
                
                detections.append({
                    "class": "person",
                    "confidence": float(confidence),
                    "bbox": [x1, y1, x2, y2]
                })
        
        return detections
    
    def detect(self, frame: np.ndarray) -> List[dict]:
        """
        Detecta pessoas no frame.
        """
        original_shape = frame.shape[:2]
        
        # Preprocessar
        input_tensor = self.preprocess(frame)
        
        # Inferência
        start_time = time.time()
        result = self.compiled_model([input_tensor])[self.output_layer]
        inference_time = (time.time() - start_time) * 1000
        
        # Postprocessar
        detections = self.postprocess(result, original_shape)
        
        if detections:
            print(f"Detecção: {len(detections)} pessoa(s) | Tempo: {inference_time:.2f}ms")
        
        return detections
