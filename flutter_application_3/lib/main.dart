import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:typed_data';

void main() {
  runApp(const MyApp());
}

class ProfileModel {
  final Uint8List? avatarBytes;
  final String userName;
  final String email;

  ProfileModel({
    this.avatarBytes,
    required this.userName,
    required this.email,
  });

  ProfileModel copyWith({
    Uint8List? avatarBytes,
    String? userName,
    String? email,
  }) {
    return ProfileModel(
      avatarBytes: avatarBytes ?? this.avatarBytes,
      userName: userName ?? this.userName,
      email: email ?? this.email,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'avatarBytes': avatarBytes != null ? List<int>.from(avatarBytes!) : null,
      'userName': userName,
      'email': email,
    };
  }

  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    final avatarBytesRaw = map['avatarBytes'];
    Uint8List? avatarBytes;

    // Безопасная конвертация List<dynamic> → Uint8List
    if (avatarBytesRaw is List<dynamic>) {
      try {
        avatarBytes = Uint8List.fromList(
          avatarBytesRaw.map((e) => e as int).toList(),
        );
      } catch (e) {
        print('Ошибка при загрузке аватара: $e');
        avatarBytes = null;
      }
    }

    return ProfileModel(
      avatarBytes: avatarBytes,
      userName: map['userName'] ?? 'Салтыкова Дарья Артёмовна',
      email: map['email'] ?? 'buzunova475@gmail.com',
    );
  }
}

// События
abstract class ProfileEvent {}

class LoadProfileEvent extends ProfileEvent {}

class ChangeAvatarEvent extends ProfileEvent {
  final String imagePath;
  ChangeAvatarEvent(this.imagePath);
}

class DeleteAvatarEvent extends ProfileEvent {}

class UpdateUserInfoEvent extends ProfileEvent {
  final String userName;
  final String email;
  UpdateUserInfoEvent({required this.userName, required this.email});
}

// Состояния
abstract class ProfileState {}

class ProfileInitial extends ProfileState {}

class ProfileLoading extends ProfileState {}

class ProfileLoaded extends ProfileState {
  final ProfileModel profile;
  final bool showAnimation;

  ProfileLoaded(this.profile, {this.showAnimation = false});
}

class ProfileError extends ProfileState {
  final String message;
  ProfileError(this.message);
}

// BLoC
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc() : super(ProfileInitial()) {
    on<LoadProfileEvent>(_onLoadProfile);
    on<ChangeAvatarEvent>(_onChangeAvatar);
    on<DeleteAvatarEvent>(_onDeleteAvatar);
    on<UpdateUserInfoEvent>(_onUpdateUserInfo);
  }

  Future<void> _onLoadProfile(LoadProfileEvent event, Emitter<ProfileState> emit) async {
    emit(ProfileLoading());
    try {
      final prefs = await SharedPreferences.getInstance();
      final profileData = prefs.getString('profile');

      ProfileModel profile;
      if (profileData != null) {
        final decoded = json.decode(profileData) as Map<String, dynamic>;
        profile = ProfileModel.fromMap(decoded);
      } else {
        profile = ProfileModel(
          userName: 'Салтыкова Дарья Артёмовна',
          email: 'buzunova475@gmail.com',
        );
        await _saveProfile(profile);
      }

      emit(ProfileLoaded(profile));
    } catch (e) {
      emit(ProfileError('Ошибка загрузки профиля: $e'));
    }
  }

  Future<void> _onChangeAvatar(ChangeAvatarEvent event, Emitter<ProfileState> emit) async {
    final currentState = state;
    if (currentState is ProfileLoaded) {
      try {
        // ✅ Используем XFile — работает в Web!
        final xFile = XFile(event.imagePath);
        final bytes = await xFile.readAsBytes();

        final updatedProfile = currentState.profile.copyWith(avatarBytes: bytes);
        await _saveProfile(updatedProfile);

        emit(ProfileLoaded(updatedProfile, showAnimation: true));
        await Future.delayed(const Duration(milliseconds: 500));
        emit(ProfileLoaded(updatedProfile));
      } catch (e) {
        emit(ProfileError('Не удалось загрузить изображение: $e'));
      }
    }
  }

  Future<void> _onDeleteAvatar(DeleteAvatarEvent event, Emitter<ProfileState> emit) async {
    final currentState = state;
    if (currentState is ProfileLoaded) {
      final updatedProfile = currentState.profile.copyWith(avatarBytes: null);
      await _saveProfile(updatedProfile);
      emit(ProfileLoaded(updatedProfile, showAnimation: true));
      await Future.delayed(const Duration(milliseconds: 500));
      emit(ProfileLoaded(updatedProfile));
    }
  }

  Future<void> _onUpdateUserInfo(UpdateUserInfoEvent event, Emitter<ProfileState> emit) async {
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

  Future<void> _saveProfile(ProfileModel profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('profile', json.encode(profile.toMap()));
  }
}

// Виджет аватара
class AvatarWidget extends StatelessWidget {
  final Uint8List? avatarBytes;
  final bool showAnimation;
  final VoidCallback onTap;

  const AvatarWidget({
    Key? key,
    this.avatarBytes,
    required this.showAnimation,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
          width: showAnimation ? 140 : 120,
          height: showAnimation ? 140 : 120,
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.blue, width: 3),
                ),
                child: CircleAvatar(
                  radius: 60,
                  backgroundColor: Colors.grey[200],
                  backgroundImage: _getAvatarImage(),
                ),
              ),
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

  ImageProvider? _getAvatarImage() {
    if (avatarBytes != null) {
      try {
        return MemoryImage(avatarBytes!);
      } catch (e) {
        print('Ошибка отображения аватара из памяти: $e');
      }
    }
    // Всегда возвращаем AssetImage как fallback
    return const AssetImage('assets/images/horse.png');
  }
}

// Виджет информации о пользователе
class UserInfoWidget extends StatelessWidget {
  final ProfileModel profile;

  const UserInfoWidget({Key? key, required this.profile}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoItem(icon: Icons.person, title: 'Имя пользователя', value: profile.userName),
            const SizedBox(height: 16),
            _buildInfoItem(icon: Icons.email, title: 'Email', value: profile.email),
            const SizedBox(height: 16),
            _buildInfoItem(
              icon: Icons.photo_library,
              title: 'Аватар',
              value: profile.avatarBytes != null ? 'Установлен' : 'По умолчанию (horse.png)',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem({required IconData icon, required String title, required String value}) {
    return Row(
      children: [
        Icon(icon, color: Colors.blue, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Экран профиля
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProfileBloc>().add(LoadProfileEvent());
    });
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      if (image != null) {
        context.read<ProfileBloc>().add(ChangeAvatarEvent(image.path));
      }
    } catch (e) {
      _showErrorSnackBar('Ошибка выбора изображения: $e');
    }
  }

  void _deleteAvatar() {
    context.read<ProfileBloc>().add(DeleteAvatarEvent());
  }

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
      body: BlocConsumer<ProfileBloc, ProfileState>(
        listener: (context, state) {
          if (state is ProfileError) {
            _showErrorSnackBar(state.message);
          }
        },
        builder: (context, state) {
          if (state is ProfileLoading || state is ProfileInitial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is ProfileLoaded) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  AvatarWidget(
                    avatarBytes: state.profile.avatarBytes,
                    showAnimation: state.showAnimation,
                    onTap: _pickImage,
                  ),
                  const SizedBox(height: 20),
                  if (state.profile.avatarBytes != null)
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
                  UserInfoWidget(profile: state.profile),
                ],
              ),
            );
          }

          // Обработка ошибки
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

// Корневой виджет
class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProfileBloc(),
      child: MaterialApp(
        title: 'Flutter Profile App',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          useMaterial3: true,
        ),
        home: const ProfileScreen(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}