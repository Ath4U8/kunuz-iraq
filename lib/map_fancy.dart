import 'package:flutter/material.dart';

class MapFancy extends StatelessWidget {
  const MapFancy({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0B1035), // ليل أزرق غامق
              Color(0xFF1A2A6C),
              Color(0xFF2E1A5E), // بنفسجي مثل صورة المطرقة
            ],
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 20),
              // عنوان فخم
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade600,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: Colors.amber.withOpacity(0.8), blurRadius: 20, spreadRadius: 2),
                  ],
                ),
                child: const Text(
                  'كنوز العراق - استكشاف العوالم',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              const SizedBox(height: 20),

              // عالم بابل - أخضر
              _worldCard(
                title: 'بابل',
                subtitle: '0 / 15',
                colors: [Color(0xFF00C853), Color(0xFF00695C)],
                icon: '🏛️',
                levels: [1, 2, 3, 4, 5],
              ),
              const SizedBox(height: 16),

              // عالم كربلاء - صحرا ذهبي
              _worldCard(
                title: 'كربلاء',
                subtitle: '0 / 15',
                colors: [Color(0xFFFFB300), Color(0xFFFF6D00)],
                icon: '🕌',
                levels: [6, 7, 8, 9, 10],
              ),
              const SizedBox(height: 16),

              // عالم البصرة - بحر أزرق
              _worldCard(
                title: 'البصرة',
                subtitle: 'قريباً',
                colors: [Color(0xFF00B0FF), Color(0xFF01579B)],
                icon: '🌊',
                levels: [11, 12, 13, 14, 15],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _worldCard({required String title, required String subtitle, required List<Color> colors, required String icon, required List<int> levels}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.6), width: 2),
        boxShadow: [
          BoxShadow(color: colors[0].withOpacity(0.7), blurRadius: 22, spreadRadius: 1),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$icon  $title', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.3), borderRadius: BorderRadius.circular(12)),
                child: Text(subtitle, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // الطريق اليلمع
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: levels.map((n) {
              bool isOpen = n == 1;
              return Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isOpen ? Colors.amber : Colors.white.withOpacity(0.25),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: isOpen
                      ? [BoxShadow(color: Colors.amber.withOpacity(0.9), blurRadius: 16, spreadRadius: 3)]
                      : [BoxShadow(color: Colors.blue.withOpacity(0.6), blurRadius: 10, spreadRadius: 1)],
                ),
                child: Center(
                  child: isOpen
                      ? Text('$n', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white))
                      : const Icon(Icons.lock, color: Colors.white, size: 20),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
