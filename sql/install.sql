CREATE TABLE IF NOT EXISTS `bc_phone_messages` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `sender` VARCHAR(20) NOT NULL,
  `receiver` VARCHAR(20) NOT NULL,
  `sender_name` VARCHAR(80) NOT NULL DEFAULT '',
  `message` VARCHAR(500) NOT NULL,
  `is_read` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  INDEX `idx_phone_conversation` (`sender`, `receiver`, `id`)
);

CREATE TABLE IF NOT EXISTS `bc_phone_contacts` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `citizenid` VARCHAR(50) NOT NULL,
  `name` VARCHAR(80) NOT NULL,
  `number` VARCHAR(20) NOT NULL,
  PRIMARY KEY (`id`),
  INDEX `idx_phone_contacts_citizen` (`citizenid`)
);

CREATE TABLE IF NOT EXISTS `bc_phone_settings` (
  `citizenid` VARCHAR(50) NOT NULL,
  `wallpaper` VARCHAR(40) NOT NULL DEFAULT 'aurora',
  `ringtone` VARCHAR(40) NOT NULL DEFAULT 'classic',
  `notifications` TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (`citizenid`)
);

CREATE TABLE IF NOT EXISTS `bc_phone_service_requests` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `citizenid` VARCHAR(50) NOT NULL,
  `player_name` VARCHAR(100) NOT NULL,
  `phone_number` VARCHAR(20) NOT NULL DEFAULT '',
  `service` VARCHAR(30) NOT NULL,
  `message` VARCHAR(500) NOT NULL,
  `x` DOUBLE NOT NULL DEFAULT 0,
  `y` DOUBLE NOT NULL DEFAULT 0,
  `z` DOUBLE NOT NULL DEFAULT 0,
  `status` VARCHAR(20) NOT NULL DEFAULT 'open',
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  INDEX `idx_phone_service_status` (`status`, `service`)
);


CREATE TABLE IF NOT EXISTS `bc_phone_photos` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `citizenid` VARCHAR(50) NOT NULL,
  `image` MEDIUMTEXT NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  INDEX `idx_bc_phone_photos_citizen` (`citizenid`, `id`)
);
