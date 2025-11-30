import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chewie/chewie.dart';
import 'package:video_player/video_player.dart';
import '../providers/alert_provider.dart';
import '../models/alert.dart';

class AlertDetailScreen extends ConsumerStatefulWidget {
  final String alertId;

  const AlertDetailScreen({super.key, required this.alertId});

  @override
  ConsumerState<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends ConsumerState<AlertDetailScreen> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;

  @override
  void dispose() {
    _videoController?.dispose();
    _chewieController?.dispose();
    super.dispose();
  }

  Future<void> _initializeVideo(String url) async {
    _videoController = VideoPlayerController.networkUrl(Uri.parse(url));
    await _videoController!.initialize();
    
    _chewieController = ChewieController(
      videoPlayerController: _videoController!,
      autoPlay: false,
      looping: false,
      aspectRatio: 16 / 9,
    );
    
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final alertAsync = ref.watch(alertDetailsProvider(widget.alertId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do Alerta'),
      ),
      body: alertAsync.when(
        data: (alert) {
          if (alert == null) {
            return const Center(child: Text('Alerta não encontrado'));
          }

          // Inicializar vídeo se disponível
          if (alert.videoClipUrl != null && _chewieController == null) {
            _initializeVideo(alert.videoClipUrl!);
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Vídeo ou Snapshot
                if (_chewieController != null)
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Chewie(controller: _chewieController!),
                  )
                else if (alert.snapshotUrl != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      alert.snapshotUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 200,
                        color: Colors.grey[800],
                        child: const Icon(Icons.broken_image, size: 60),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.grey[800],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Icon(Icons.videocam_off, size: 60),
                    ),
                  ),
                
                const SizedBox(height: 24),
                
                // Status Badge
                _buildStatusBadge(alert),
                
                const SizedBox(height: 16),
                
                // Info Cards
                _buildInfoCard('Câmera', alert.cameraId),
                _buildInfoCard('Data/Hora', _formatDateTime(alert.timestamp)),
                _buildInfoCard(
                  'Confiança Inicial',
                  '${(alert.initialConfidence * 100).toStringAsFixed(0)}%',
                ),
                if (alert.aiDescription != null)
                  _buildInfoCard('Análise IA', alert.aiDescription!),
                
                const SizedBox(height: 24),
                
                // Ações
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          // Marcar como falso positivo
                          _updateStatus('dismissed');
                        },
                        icon: const Icon(Icons.close),
                        label: const Text('Descartar'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey[700],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          // Arquivar
                          _updateStatus('archived');
                        },
                        icon: const Icon(Icons.archive),
                        label: const Text('Arquivar'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6C63FF),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('Erro: $error')),
      ),
    );
  }

  Widget _buildStatusBadge(Alert alert) {
    Color color;
    IconData icon;
    String label;

    if (alert.isVerifiedThreat) {
      color = Colors.red;
      icon = Icons.warning;
      label = 'AMEAÇA CONFIRMADA';
    } else if (alert.status == 'dismissed') {
      color = Colors.grey;
      icon = Icons.check_circle;
      label = 'DESCARTADO';
    } else {
      color = Colors.orange;
      icon = Icons.pending;
      label = 'PENDENTE';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String label, String value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Text(
                label,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} às ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void _updateStatus(String status) {
    // Implementar atualização no Supabase
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Status atualizado para: $status')),
    );
    Navigator.pop(context);
  }
}
