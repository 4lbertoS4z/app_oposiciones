import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'models/exam.dart';
import 'models/question.dart';
import 'models/attempt.dart';
import 'models/attempt_question.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._internal();
  AppDatabase._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  static void initFfi() {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  Future<Database> _initDatabase({String? customPath}) async {
    initFfi();
    String dbPath;
    if (customPath != null) {
      dbPath = customPath;
    } else {
      final appDocDir = await getApplicationDocumentsDirectory();
      dbPath = p.join(appDocDir.path, 'app_oposiciones.db');
    }

    return await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON;');
        },
        onCreate: (db, version) async {
          await _createTables(db);
        },
      ),
    );
  }

  /// Permite inicializar con base de datos en memoria para pruebas automáticas
  Future<void> initInMemory() async {
    initFfi();
    _db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON;');
        },
        onCreate: (db, version) async {
          await _createTables(db);
        },
      ),
    );
  }

  Future<void> _createTables(Database db) async {
    // 1. Tabla exams
    await db.execute('''
      CREATE TABLE exams (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        anio INTEGER,
        penalizacion_error REAL NOT NULL DEFAULT 0.3333,
        importado_en TEXT NOT NULL
      )
    ''');

    // 2. Tabla questions
    await db.execute('''
      CREATE TABLE questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exam_id INTEGER NOT NULL,
        numero INTEGER NOT NULL,
        enunciado TEXT NOT NULL,
        opcion_a TEXT NOT NULL,
        opcion_b TEXT NOT NULL,
        opcion_c TEXT NOT NULL,
        opcion_d TEXT NOT NULL,
        correcta TEXT NOT NULL,
        tema TEXT,
        bloquear_orden INTEGER NOT NULL DEFAULT 0,
        reserva INTEGER NOT NULL DEFAULT 0,
        hash_enunciado TEXT NOT NULL,
        FOREIGN KEY (exam_id) REFERENCES exams (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('CREATE INDEX idx_questions_exam_id ON questions(exam_id)');
    await db.execute('CREATE INDEX idx_questions_hash ON questions(hash_enunciado)');

    // 3. Tabla attempts
    await db.execute('''
      CREATE TABLE attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        modo TEXT NOT NULL,
        estado TEXT NOT NULL,
        iniciado_en TEXT NOT NULL,
        finalizado_en TEXT,
        total INTEGER NOT NULL,
        aciertos INTEGER,
        errores INTEGER,
        blancos INTEGER,
        penalizacion_error REAL NOT NULL,
        nota REAL,
        duracion_seg INTEGER,
        semilla INTEGER NOT NULL
      )
    ''');

    // 4. Tabla attempt_questions
    await db.execute('''
      CREATE TABLE attempt_questions (
        attempt_id INTEGER NOT NULL,
        posicion INTEGER NOT NULL,
        question_id INTEGER NOT NULL,
        orden_opciones TEXT NOT NULL,
        respuesta TEXT,
        es_correcta INTEGER,
        marcada INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (attempt_id, posicion),
        FOREIGN KEY (attempt_id) REFERENCES attempts (id) ON DELETE CASCADE,
        FOREIGN KEY (question_id) REFERENCES questions (id)
      )
    ''');
    await db.execute('CREATE INDEX idx_attempt_questions_attempt_id ON attempt_questions(attempt_id)');

    // 5. Tabla settings
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  // --- Operaciones de SETTINGS ---
  Future<String?> getSetting(String key) async {
    final db = await database;
    final maps = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    if (maps.isEmpty) return null;
    return maps.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Operaciones de EXAMS ---

  Future<int> insertExam(Exam exam) async {
    final db = await database;
    return await db.insert('exams', exam.toMap());
  }

  Future<List<Exam>> getAllExams() async {
    final db = await database;
    final maps = await db.query('exams', orderBy: 'importado_en DESC');
    return maps.map((e) => Exam.fromMap(e)).toList();
  }

  Future<Exam?> getExamById(int id) async {
    final db = await database;
    final maps = await db.query('exams', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Exam.fromMap(maps.first);
  }

  Future<Exam?> findExamByNameAndYear(String name, int? year) async {
    final db = await database;
    final maps = await db.query(
      'exams',
      where: year == null ? 'nombre = ? AND anio IS NULL' : 'nombre = ? AND anio = ?',
      whereArgs: year == null ? [name] : [name, year],
    );
    if (maps.isEmpty) return null;
    return Exam.fromMap(maps.first);
  }

  Future<int> deleteExam(int id) async {
    final db = await database;
    return await db.delete('exams', where: 'id = ?', whereArgs: [id]);
  }

  // --- Operaciones de QUESTIONS ---

  Future<void> insertQuestions(List<Question> questions) async {
    final db = await database;
    final batch = db.batch();
    for (final q in questions) {
      batch.insert('questions', q.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<List<Question>> getQuestionsByExamIds(List<int> examIds, {bool excludeReserva = true}) async {
    if (examIds.isEmpty) return [];
    final db = await database;
    final placeholders = List.filled(examIds.length, '?').join(',');
    final where = excludeReserva
        ? 'exam_id IN ($placeholders) AND reserva = 0'
        : 'exam_id IN ($placeholders)';
    final maps = await db.query(
      'questions',
      where: where,
      whereArgs: examIds,
      orderBy: 'exam_id, numero',
    );
    return maps.map((m) => Question.fromMap(m)).toList();
  }

  Future<int> countQuestionsForExam(int examId) async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM questions WHERE exam_id = ?', [examId]);
    if (result.isEmpty) return 0;
    return (result.first['count'] as int?) ?? 0;
  }

  // --- Operaciones de ATTEMPTS ---

  Future<int> insertAttempt(Attempt attempt) async {
    final db = await database;
    return await db.insert('attempts', attempt.toMap());
  }

  Future<void> insertAttemptQuestions(List<AttemptQuestion> questions) async {
    final db = await database;
    final batch = db.batch();
    for (final aq in questions) {
      batch.insert('attempt_questions', aq.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> updateAttemptQuestionAnswer({
    required int attemptId,
    required int posicion,
    String? respuesta,
    bool clearRespuesta = false,
  }) async {
    final db = await database;
    await db.update(
      'attempt_questions',
      {'respuesta': clearRespuesta ? null : respuesta},
      where: 'attempt_id = ? AND posicion = ?',
      whereArgs: [attemptId, posicion],
    );
  }

  Future<void> toggleAttemptQuestionMark({
    required int attemptId,
    required int posicion,
    required bool marcada,
  }) async {
    final db = await database;
    await db.update(
      'attempt_questions',
      {'marcada': marcada ? 1 : 0},
      where: 'attempt_id = ? AND posicion = ?',
      whereArgs: [attemptId, posicion],
    );
  }

  Future<Attempt?> getOngoingAttempt() async {
    final db = await database;
    final maps = await db.query(
      'attempts',
      where: "estado = 'en_curso'",
      orderBy: 'iniciado_en DESC',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Attempt.fromMap(maps.first);
  }

  Future<Attempt?> getLastFinishedAttempt() async {
    final db = await database;
    final maps = await db.query(
      'attempts',
      where: "estado = 'finalizado'",
      orderBy: 'finalizado_en DESC',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Attempt.fromMap(maps.first);
  }

  Future<Attempt?> getAttemptById(int id) async {
    final db = await database;
    final maps = await db.query('attempts', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Attempt.fromMap(maps.first);
  }

  Future<List<AttemptQuestion>> getAttemptQuestions(int attemptId) async {
    final db = await database;
    final results = await db.rawQuery('''
      SELECT 
        aq.attempt_id, aq.posicion, aq.question_id, aq.orden_opciones, 
        aq.respuesta, aq.es_correcta, aq.marcada,
        q.exam_id, q.numero, q.enunciado, q.opcion_a, q.opcion_b, q.opcion_c, q.opcion_d,
        q.correcta, q.tema, q.bloquear_orden, q.reserva, q.hash_enunciado
      FROM attempt_questions aq
      JOIN questions q ON aq.question_id = q.id
      WHERE aq.attempt_id = ?
      ORDER BY aq.posicion ASC
    ''', [attemptId]);

    return results.map((row) {
      final qMap = {
        'id': row['question_id'],
        'exam_id': row['exam_id'],
        'numero': row['numero'],
        'enunciado': row['enunciado'],
        'opcion_a': row['opcion_a'],
        'opcion_b': row['opcion_b'],
        'opcion_c': row['opcion_c'],
        'opcion_d': row['opcion_d'],
        'correcta': row['correcta'],
        'tema': row['tema'],
        'bloquear_orden': row['bloquear_orden'],
        'reserva': row['reserva'],
        'hash_enunciado': row['hash_enunciado'],
      };
      final question = Question.fromMap(qMap);
      return AttemptQuestion.fromMap(row, question);
    }).toList();
  }

  Future<void> finalizeAttemptTransaction({
    required int attemptId,
    required List<AttemptQuestion> gradedQuestions,
    required int aciertos,
    required int errores,
    required int blancos,
    required double nota,
    required int duracionSeg,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      // 1. Actualizar cada attempt_question con su es_correcta y respuesta
      for (final aq in gradedQuestions) {
        await txn.update(
          'attempt_questions',
          {
            'es_correcta': aq.esCorrecta == null ? null : (aq.esCorrecta! ? 1 : 0),
            'respuesta': aq.respuesta,
          },
          where: 'attempt_id = ? AND posicion = ?',
          whereArgs: [attemptId, aq.posicion],
        );
      }

      // 2. Actualizar el intento
      await txn.update(
        'attempts',
        {
          'estado': 'finalizado',
          'finalizado_en': DateTime.now().toIso8601String(),
          'aciertos': aciertos,
          'errores': errores,
          'blancos': blancos,
          'nota': nota,
          'duracion_seg': duracionSeg,
        },
        where: 'id = ?',
        whereArgs: [attemptId],
      );
    });
  }

  Future<List<Attempt>> getAllAttempts() async {
    final db = await database;
    final maps = await db.query(
      'attempts',
      where: "estado = 'finalizado'",
      orderBy: 'finalizado_en DESC, iniciado_en DESC',
    );
    return maps.map((m) => Attempt.fromMap(m)).toList();
  }

  Future<int> deleteAttempt(int id) async {
    final db = await database;
    return await db.delete('attempts', where: 'id = ?', whereArgs: [id]);
  }

  // --- SECCIÓN 6.4: Test de falladas ---
  /// Selecciona las preguntas cuya última aparición en un test finalizado fue un error
  /// o una respuesta en blanco. Una pregunta deja de aparecer cuando se acierta en un test posterior.
  Future<List<Question>> getFailedOrBlankQuestions() async {
    final db = await database;
    final result = await db.rawQuery('''
      WITH latest_attempts AS (
        SELECT 
          aq.question_id,
          aq.es_correcta,
          a.finalizado_en,
          ROW_NUMBER() OVER(PARTITION BY aq.question_id ORDER BY a.finalizado_en DESC, aq.attempt_id DESC) as rn
        FROM attempt_questions aq
        JOIN attempts a ON aq.attempt_id = a.id
        WHERE a.estado = 'finalizado'
      )
      SELECT q.*
      FROM latest_attempts la
      JOIN questions q ON la.question_id = q.id
      WHERE la.rn = 1 AND (la.es_correcta = 0 OR la.es_correcta IS NULL)
      ORDER BY q.exam_id, q.numero
    ''');

    return result.map((m) => Question.fromMap(m)).toList();
  }

  // --- BACKUP: Copia de seguridad ---
  Future<String> getDatabasePath() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    return p.join(appDocDir.path, 'app_oposiciones.db');
  }

  Future<void> exportBackup(String destinationPath) async {
    final srcPath = await getDatabasePath();
    final srcFile = File(srcPath);
    if (await srcFile.exists()) {
      await srcFile.copy(destinationPath);
    } else {
      throw Exception('La base de datos todavía no existe.');
    }
  }

  Future<void> importBackup(String sourcePath) async {
    final targetPath = await getDatabasePath();
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
    final sourceFile = File(sourcePath);
    await sourceFile.copy(targetPath);
    _db = await _initDatabase(customPath: targetPath);
  }
}
