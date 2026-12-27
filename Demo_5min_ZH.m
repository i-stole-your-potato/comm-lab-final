%% 0  Setup
d = 'usrp/results/ota_20261208/timing/';
app = gcc_demo;
%% 1  0:00  System
figure; image(imread('figures/01_system.png')); axis image off
%% 2  0:30  PC
app.setCase('PC-GCC',15,-Inf,0,2,500,20261201);
figure(app.figure);
fprintf('PC feasibility: %.4f%%\n',100*asin(0.3)/(2*pi));
%% 3  1:15  FC
app.setCase('FC-GCC',15,-Inf,0,2,500,20261201);
figure(app.figure);
%% 4  2:00  NMSE -10 dB
app.setCase('FC-GCC',15,-10,0,2,500,20261201);
figure(app.figure);
%% 5  2:30  NMSE 0 dB
app.setCase('FC-GCC',15,0,0,2,500,20261201);
figure(app.figure);
%% 6  3:00  BER
figure; image(imread('figures/11_ber_theory.png')); axis image off
%% 7  3:30  Measured BER and constellation
T = readtable([d 'detectors.csv']);
T.BER_pct = 100*(T.IErrors + T.QErrors)./T.Bits;
disp(T(:,{'Mode','Detector','Bits','BER_pct'}))
figure; image(imread([d 'paired_constellation.png'])); axis image off
%% Backup only: select the command after the comment sign and press F9
% figure; image(imread('figures/05_csi.png')); axis image off
