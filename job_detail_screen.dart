// screens/job_detail_screen.dart
import 'package:flutter/material.dart';

class JobDetailScreen extends StatelessWidget {
  const JobDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Récupérer les données passées depuis MyJobsScreen
    final Map<String, dynamic> job =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;

    // Données simulées des devis reçus
    final List<Map<String, dynamic>> bids = [
      {
        'tech_name': 'Ahmed Tech',
        'rating': 4.8,
        'price': 42000,
        'delay': '2 jours',
        'message': 'Je peux installer les caméras HD demain.',
      },
      {
        'tech_name': 'Pro Électrique DZ',
        'rating': 4.5,
        'price': 48000,
        'delay': '3 jours',
        'message': 'Installation complète avec garantie 1 an.',
      },
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Détail de la Demande'),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // En-tête
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: job['status'] == 'open'
                                ? Colors.blue.withOpacity(0.1)
                                : job['status'] == 'in_progress'
                                    ? Colors.orange.withOpacity(0.1)
                                    : Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            job['status'] == 'open'
                                ? 'Ouverte'
                                : job['status'] == 'in_progress'
                                    ? 'En cours'
                                    : 'Terminée',
                            style: TextStyle(
                              color: job['status'] == 'open'
                                  ? Colors.blue
                                  : job['status'] == 'in_progress'
                                      ? Colors.orange
                                      : Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (job['urgent'])
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text('Urgent', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      job['title'],
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${job['service']} • ${job['budget']} DZD',
                      style: const TextStyle(color: Colors.grey, fontSize: 15),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 18, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(job['location'] ?? 'Non spécifiée', style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(job['date'], style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Description
            const Text('Description', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  job['description'] ?? 'Aucune description fournie.',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Photos (simulation)
            const Text('Photos jointes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SizedBox(
              height: 120,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                itemBuilder: (ctx, i) {
                  return Container(
                    margin: const EdgeInsets.only(right: 12),
                    width: 120,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(12),
                      image: const DecorationImage(
                        image: NetworkImage('https://via.placeholder.com/120'),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: const Center(
                      child: Icon(Icons.image, size: 40, color: Colors.white70),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 30),

            // Devis reçus
            Text(
              'Devis reçus (${bids.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            if (bids.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text('Aucun devis pour le moment', style: TextStyle(color: Colors.grey)),
                  ),
                ),
              )
            else
              ...bids.map((bid) => Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFF1976D2),
                        child: Text(
                          bid['tech_name'].toString().substring(0, 1).toUpperCase(),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                      title: Text(bid['tech_name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.star, size: 16, color: Colors.amber),
                              const SizedBox(width: 4),
                              Text('${bid['rating']}'),
                              const Spacer(),
                              Text('${bid['price']} DZD • ${bid['delay']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(bid['message'], style: const TextStyle(fontSize: 13)),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Devis de ${bid['tech_name']} accepté !')),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            child: const Text('Accepter', style: TextStyle(fontSize: 12)),
                          ),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () {
                              Navigator.pushNamed(context, '/chat_list', arguments: bid['tech_name']);
                            },
                            child: const Text('Discuter', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  )),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
