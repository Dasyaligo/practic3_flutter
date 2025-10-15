// Импортируем основной пакет Flutter для создания пользовательского интерфейса
import 'package:flutter/material.dart';

// Импортируем пакет flutter_bloc для управления состоянием с использованием архитектуры BLoC
import 'package:flutter_bloc/flutter_bloc.dart';

// Импортируем пакет image_picker для выбора изображений из галереи или камеры
import 'package:image_picker/image_picker.dart';

// Импортируем shared_preferences для сохранения данных профиля между сессиями приложения
import 'package:shared_preferences/shared_preferences.dart';

// Импортируем библиотеку для работы с JSON-кодированием и декодированием
import 'dart:convert';

// Импортируем библиотеку для работы с файловой системой (например, для отображения изображений из файлов)
import 'dart:io';

// Точка входа в приложение: запускает виджет MyApp
void main() {
  runApp(const MyApp());
}

// Класс, представляющий модель данных профиля пользователя
class ProfileModel {
  // Путь к аватару (может отсутствовать)
  final String? avatarPath;
  // Имя пользователя (обязательное)
  final String userName;
  // Email пользователя (обязательное)
  final String email;

  // Конструктор модели профиля с именованными параметрами
  ProfileModel({
    this.avatarPath,
    required this.userName,
    required this.email,
  });

  // Метод для создания копии объекта с возможностью замены отдельных полей
  ProfileModel copyWith({
    String? avatarPath,
    String? userName,
    String? email,
  }) {
    return ProfileModel(
      avatarPath: avatarPath ?? this.avatarPath,
      userName: userName ?? this.userName,
      email: email ?? this.email,
    );
  }

  // Преобразует объект в Map для последующего сохранения в JSON
  Map<String, dynamic> toMap() {
    return {
      'avatarPath': avatarPath,
      'userName': userName,
      'email': email,
    };
  }

  // Фабричный конструктор для создания объекта из Map (например, из JSON)
  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    return ProfileModel(
      avatarPath: map['avatarPath'],
      // Указываем значения по умолчанию, если данные отсутствуют
      userName: map['userName'] ?? 'Алексей Иванов',
      email: map['email'] ?? 'alexey@example.com',
    );
  }
}

// Абстрактный базовый класс для всех событий, которые могут происходить в BLoC
abstract class ProfileEvent {}

// Событие: загрузить профиль при старте
class LoadProfileEvent extends ProfileEvent {}

// Событие: изменить аватар
class ChangeAvatarEvent extends ProfileEvent {
  final String? imagePath; // Путь к новому изображению

  ChangeAvatarEvent(this.imagePath);
}

// Событие: удалить аватар
class DeleteAvatarEvent extends ProfileEvent {}

// Событие: обновить имя и email пользователя
class UpdateUserInfoEvent extends ProfileEvent {
  final String userName;
  final String email;

  UpdateUserInfoEvent({required this.userName, required this.email});
}

// Абстрактный базовый класс для всех состояний BLoC
abstract class ProfileState {}

// Начальное состояние (до загрузки)
class ProfileInitial extends ProfileState {}

// Состояние: идёт загрузка данных
class ProfileLoading extends ProfileState {}

// Состояние: профиль успешно загружен
class ProfileLoaded extends ProfileState {
  final ProfileModel profile;         // Данные профиля
  final bool showAnimation;           // Флаг для запуска анимации аватара

  ProfileLoaded(this.profile, {this.showAnimation = false});
}

// Состояние: произошла ошибка
class ProfileError extends ProfileState {
  final String message; // Сообщение об ошибке

  ProfileError(this.message);
}

// BLoC-класс для обработки событий и управления состоянием профиля
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  // Конструктор: начальное состояние — ProfileInitial
  ProfileBloc() : super(ProfileInitial()) {
    // Регистрируем обработчики для каждого типа события
    on<LoadProfileEvent>(_onLoadProfile);
    on<ChangeAvatarEvent>(_onChangeAvatar);
    on<DeleteAvatarEvent>(_onDeleteAvatar);
    on<UpdateUserInfoEvent>(_onUpdateUserInfo);
  }

  // Обработчик события загрузки профиля
  Future<void> _onLoadProfile(
    LoadProfileEvent event,
    Emitter<ProfileState> emit,
  ) async {
    emit(ProfileLoading()); // Показываем индикатор загрузки
    try {
      // Получаем экземпляр SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      // Читаем сохранённые данные профиля как строку JSON
      final profileData = prefs.getString('profile');
      
      ProfileModel profile;
      if (profileData != null) {
        // Если данные есть — декодируем их в объект
        profile = ProfileModel.fromMap(json.decode(profileData));
      } else {
        // Если нет — создаём профиль по умолчанию
        profile = ProfileModel(
          userName: 'Салтыкова Дарья Артёмовна',
          email: 'buzunova475@gmail.com',
        );
        // Сохраняем его в память
        await _saveProfile(profile);
      }
      
      // Эмитируем состояние "загружено"
      emit(ProfileLoaded(profile));
    } catch (e) {
      // В случае ошибки — эмитируем состояние ошибки
      emit(ProfileError('Ошибка загрузки профиля: $e'));
    }
  }

  // Обработчик события изменения аватара
  Future<void> _onChangeAvatar(
    ChangeAvatarEvent event,
    Emitter<ProfileState> emit,
  ) async {
    // Проверяем, что текущее состояние — загруженный профиль
    final currentState = state;
    if (currentState is ProfileLoaded) {
      // Создаём обновлённую копию профиля с новым путём аватара
      final updatedProfile = currentState.profile.copyWith(
        avatarPath: event.imagePath,
      );
      
      // Сохраняем обновлённый профиль
      await _saveProfile(updatedProfile);
      
      // Эмитируем состояние с анимацией
      emit(ProfileLoaded(updatedProfile, showAnimation: true));
      
      // Ждём 500 мс, чтобы анимация проигралась
      await Future.delayed(const Duration(milliseconds: 500));
      // Затем убираем флаг анимации
      emit(ProfileLoaded(updatedProfile));
    }
  }

  // Обработчик события удаления аватара
  Future<void> _onDeleteAvatar(
    DeleteAvatarEvent event,
    Emitter<ProfileState> emit,
  ) async {
    final currentState = state;
    if (currentState is ProfileLoaded) {
      // Устанавливаем avatarPath в null
      final updatedProfile = currentState.profile.copyWith(
        avatarPath: null,
      );
      
      await _saveProfile(updatedProfile);
      emit(ProfileLoaded(updatedProfile, showAnimation: true));
      await Future.delayed(const Duration(milliseconds: 500));
      emit(ProfileLoaded(updatedProfile));
    }
  }

  // Обработчик события обновления имени и email
  Future<void> _onUpdateUserInfo(
    UpdateUserInfoEvent event,
    Emitter<ProfileState> emit,
  ) async {
    final currentState = state;
    if (currentState is ProfileLoaded) {
      final updatedProfile = currentState.profile.copyWith(
        userName: event.userName,
        email: event.email,
      );
      
      await _saveProfile(updatedProfile);
      emit(ProfileLoaded(updatedProfile));
    }
  }

  // Вспомогательный метод для сохранения профиля в SharedPreferences
  Future<void> _saveProfile(ProfileModel profile) async {
    final prefs = await SharedPreferences.getInstance();
    // Кодируем профиль в JSON и сохраняем под ключом 'profile'
    await prefs.setString('profile', json.encode(profile.toMap()));
  }
}

// Виджет отображения аватара пользователя
class AvatarWidget extends StatelessWidget {
  final String? avatarPath;     // Путь к изображению аватара
  final bool showAnimation;     // Нужно ли увеличить аватар (анимация)
  final VoidCallback onTap;     // Обработчик нажатия (выбор нового изображения)

  const AvatarWidget({
    Key? key,
    this.avatarPath,
    required this.showAnimation,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap, // При нажатии вызывается выбор изображения
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 500), // Длительность анимации
          curve: Curves.easeInOut,                    // Тип кривой анимации
          width: showAnimation ? 140 : 120,           // Ширина с/без анимации
          height: showAnimation ? 140 : 120,          // Высота с/без анимации
          child: Stack(
            children: [
              // Основной круг аватара с рамкой
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.blue,
                    width: 3,
                  ),
                ),
                child: CircleAvatar(
                  radius: 60,
                  backgroundColor: Colors.grey[200],
                  // Загружаем изображение (из файла или из assets)
                  backgroundImage: _getAvatarImage(),
                ),
              ),
              // Иконка камеры в правом нижнем углу
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Возвращает ImageProvider для аватара: либо из файла, либо из assets
  ImageProvider? _getAvatarImage() {
    if (avatarPath != null) {
      try {
        // Пытаемся загрузить изображение из файловой системы
        return FileImage(File(avatarPath!));
      } catch (e) {
        print('Ошибка загрузки изображения: $e');
        // При ошибке — возвращаем стандартное изображение
        return const AssetImage('assets/images/horse.png');
      }
    }
    // Если аватар не задан — возвращаем стандартное изображение
    return const AssetImage('assets/images/horse.png');
  }
}

// Виджет отображения информации о пользователе (имя, email, статус аватара)
class UserInfoWidget extends StatelessWidget {
  final ProfileModel profile; // Данные профиля

  const UserInfoWidget({Key? key, required this.profile}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4, // Тень у карточки
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), // Скруглённые углы
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Элемент: имя пользователя
            _buildInfoItem(
              icon: Icons.person,
              title: 'Имя пользователя',
              value: profile.userName,
            ),
            const SizedBox(height: 16),
            // Элемент: email
            _buildInfoItem(
              icon: Icons.email,
              title: 'Email',
              value: profile.email,
            ),
            const SizedBox(height: 16),
            // Элемент: статус аватара
            _buildInfoItem(
              icon: Icons.photo_library,
              title: 'Аватар',
              value: profile.avatarPath != null ? 'Установлен' : 'По умолчанию (horse.png)',
            ),
          ],
        ),
      ),
    );
  }

  // Вспомогательный метод для создания строки информации с иконкой
  Widget _buildInfoItem({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, color: Colors.blue, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Мелкий серый текст — заголовок поля
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 4),
              // Основной текст — значение
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Основной экран профиля (StatefulWidget, потому что нужен ImagePicker и initState)
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Экземпляр ImagePicker для выбора изображений
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    // После первого рендера отправляем событие загрузки профиля
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProfileBloc>().add(LoadProfileEvent());
    });
  }

  // Метод выбора изображения из галереи
  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery, // Источник — галерея
        maxWidth: 512,               // Макс. ширина
        maxHeight: 512,              // Макс. высота
        imageQuality: 85,            // Качество JPEG (0–100)
      );

      if (image != null) {
        // Если изображение выбрано — отправляем событие изменения аватара
        context.read<ProfileBloc>().add(ChangeAvatarEvent(image.path));
      }
    } catch (e) {
      _showErrorSnackBar('Ошибка выбора изображения: $e');
    }
  }

  // Метод удаления аватара
  void _deleteAvatar() {
    context.read<ProfileBloc>().add(DeleteAvatarEvent());
  }

  // Отображение всплывающего сообщения об ошибке
  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Профиль'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      // BlocConsumer слушает события и перестраивает UI при изменении состояния
      body: BlocConsumer<ProfileBloc, ProfileState>(
        // Слушатель: реагирует на ошибки
        listener: (context, state) {
          if (state is ProfileError) {
            _showErrorSnackBar(state.message);
          }
        },
        // Builder: отображает UI в зависимости от состояния
        builder: (context, state) {
          if (state is ProfileLoading || state is ProfileInitial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is ProfileLoaded) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Виджет аватара
                  AvatarWidget(
                    avatarPath: state.profile.avatarPath,
                    showAnimation: state.showAnimation,
                    onTap: _pickImage,
                  ),
                  const SizedBox(height: 20),
                  // Кнопка удаления аватара (показывается только если аватар установлен)
                  if (state.profile.avatarPath != null)
                    ElevatedButton.icon(
                      onPressed: _deleteAvatar,
                      icon: const Icon(Icons.delete),
                      label: const Text('Удалить фото'),
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Colors.red,
                        backgroundColor: Colors.red.withOpacity(0.1),
                      ),
                    ),
                  const SizedBox(height: 30),
                  // Карточка с информацией о пользователе
                  UserInfoWidget(profile: state.profile),
                ],
              ),
            );
          }

          // Обработка неизвестных состояний (например, ProfileError без listener)
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                const Text(
                  'Произошла ошибка',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () {
                    context.read<ProfileBloc>().add(LoadProfileEvent());
                  },
                  child: const Text('Попробовать снова'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// Корневой виджет приложения: оборачивает всё в BlocProvider
class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      // Создаём экземпляр ProfileBloc, доступный во всём дереве виджетов
      create: (context) => ProfileBloc(),
      child: MaterialApp(
        title: 'Flutter Profile App',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          useMaterial3: true, // Используем Material Design 3
        ),
        home: const ProfileScreen(), // Начальный экран
        debugShowCheckedModeBanner: false, // Скрываем баннер "DEBUG"
      ),
    );
  }
}